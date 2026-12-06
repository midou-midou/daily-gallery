package api

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"strings"
	"sync"
	"time"
)

// User is the minimal account profile consumed by the mobile profile page.
type User struct {
	ID          string `json:"id"`
	DisplayName string `json:"display_name"`
	Email       string `json:"email"`
}

type authContextKey struct{}

// Backend is a dependency-light HTTP API. It uses an in-memory account store
// so the mobile client can be exercised locally without external services;
// production deployments can replace the store with GORM-backed lookups.
type Backend struct {
	mu       sync.RWMutex
	users    map[string]User
	tokens   map[string]string
	spaces   map[string]Space
	members  map[string][]Member
	sharing  map[string]SharingState
	invites  map[string]Invite
	photos   map[string]storedPhoto
	attempts map[string]*shareAttempt
	secret   []byte
	identity func(context.Context, string) (User, bool)
	now      func() time.Time
	requests uint64
}

// New creates the local API with deterministic demo accounts.
func New(secret []byte) *Backend {
	alice := User{ID: "11111111-1111-4111-8111-111111111111", DisplayName: "Alice", Email: "alice@example.com"}
	bob := User{ID: "22222222-2222-4222-8222-222222222222", DisplayName: "Bob", Email: "bob@example.com"}
	space := Space{
		ID:        "33333333-3333-4333-8333-333333333333",
		Name:      "Weekend cabin",
		OwnerID:   alice.ID,
		CreatedAt: "2026-12-01T08:00:00Z",
	}
	return &Backend{
		users: map[string]User{
			alice.ID: alice,
			bob.ID:   bob,
		},
		tokens: map[string]string{
			"dev-alice": alice.ID,
			"dev-bob":   bob.ID,
		},
		spaces: map[string]Space{space.ID: space},
		members: map[string][]Member{
			space.ID: {
				{ID: alice.ID, DisplayName: alice.DisplayName, Role: "owner"},
				{ID: bob.ID, DisplayName: bob.DisplayName, Role: "member"},
			},
		},
		sharing: map[string]SharingState{
			space.ID + "/" + alice.ID: {SpaceID: space.ID, Mode: "manual", Revision: 1},
			space.ID + "/" + bob.ID:   {SpaceID: space.ID, Mode: "manual", Revision: 1},
		},
		invites: map[string]Invite{
			space.ID: {
				Code:       "CABIN2345",
				Link:       inviteLinkPrefix + "dev-cabin",
				Generation: 1,
			},
		},
		photos:   make(map[string]storedPhoto),
		attempts: make(map[string]*shareAttempt),
		secret:   secret,
		now:      time.Now,
	}
}

func (b *Backend) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /v1/health", b.health)
	mux.HandleFunc("POST /v1/auth/dev-login", b.devLogin)
	mux.Handle("GET /v1/me/bootstrap", b.requireAuth(http.HandlerFunc(b.bootstrap)))
	mux.Handle("POST /v1/auth/logout", b.requireAuth(http.HandlerFunc(b.logout)))
	mux.Handle("GET /v1/spaces", b.requireAuth(http.HandlerFunc(b.listSpaces)))
	mux.Handle("POST /v1/spaces", b.requireAuth(http.HandlerFunc(b.createSpace)))
	mux.Handle("GET /v1/spaces/{space}/members", b.requireAuth(http.HandlerFunc(b.listMembers)))
	mux.Handle("DELETE /v1/spaces/{space}/membership", b.requireAuth(http.HandlerFunc(b.leaveSpace)))
	mux.Handle("GET /v1/spaces/{space}/sharing", b.requireAuth(http.HandlerFunc(b.getSharing)))
	mux.Handle("PATCH /v1/spaces/{space}/sharing", b.requireAuth(http.HandlerFunc(b.patchSharing)))
	mux.Handle("GET /v1/spaces/{space}/invite", b.requireAuth(http.HandlerFunc(b.getInvite)))
	mux.Handle("POST /v1/spaces/{space}/invite/reset", b.requireAuth(http.HandlerFunc(b.resetInvite)))
	mux.Handle("POST /v1/memberships/join", b.requireAuth(http.HandlerFunc(b.join)))
	mux.Handle("GET /v1/spaces/{space}/photos", b.requireAuth(http.HandlerFunc(b.listPhotos)))
	mux.Handle("GET /v1/spaces/{space}/map-photos", b.requireAuth(http.HandlerFunc(b.mapPhotos)))
	mux.Handle("GET /v1/spaces/{space}/photos/{photo}", b.requireAuth(http.HandlerFunc(b.getPhoto)))
	mux.Handle("GET /v1/spaces/{space}/photos/{photo}/media", b.requireAuth(http.HandlerFunc(b.photoMedia)))
	mux.Handle("PATCH /v1/spaces/{space}/photos/{photo}/location", b.requireAuth(http.HandlerFunc(b.patchPhotoLocation)))
	mux.Handle("POST /v1/spaces/{space}/attempts", b.requireAuth(http.HandlerFunc(b.beginAttempt)))
	mux.Handle("PUT /v1/spaces/{space}/attempts/{attempt}/content", b.requireAuth(http.HandlerFunc(b.uploadPhoto)))
	mux.Handle("POST /v1/spaces/{space}/attempts/{attempt}/complete", b.requireAuth(http.HandlerFunc(b.completeAttempt)))
	mux.Handle("DELETE /v1/spaces/{space}/attempts/{attempt}", b.requireAuth(http.HandlerFunc(b.cancelAttempt)))
	return b.withCommonHeaders(mux)
}

func (b *Backend) health(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, http.StatusOK, map[string]any{
		"status":      "ok",
		"server_time": b.now().UTC().Format(time.RFC3339),
	})
}

func (b *Backend) devLogin(w http.ResponseWriter, r *http.Request) {
	var body struct {
		Token string `json:"token"`
		Email string `json:"email"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8<<10)).Decode(&body); err != nil {
		writeError(w, http.StatusBadRequest, "INVALID_JSON", "request body must be JSON")
		return
	}
	if body.Token != "" {
		if _, ok := b.tokens[body.Token]; ok {
			writeJSON(w, http.StatusOK, map[string]any{"access_token": body.Token})
			return
		}
		return
	}
	email := strings.ToLower(strings.TrimSpace(body.Email))
	if email == "" {
		writeError(w, http.StatusUnprocessableEntity, "INVALID_EMAIL", "email is required")
		return
	}
	b.mu.RLock()
	defer b.mu.RUnlock()
	for _, user := range b.users {
		if !strings.EqualFold(user.Email, email) {
			continue
		}
		token := "dev-" + strings.ToLower(strings.Split(user.Email, "@")[0])
		writeJSON(w, http.StatusOK, map[string]any{
			"access_token": token,
			"user":         user,
		})
		return
	}
	writeError(w, http.StatusNotFound, "ACCOUNT_NOT_FOUND", "no local account with that email")
}

func (b *Backend) bootstrap(w http.ResponseWriter, r *http.Request) {
	user, ok := userFromContext(r.Context())
	if !ok {
		writeError(w, http.StatusUnauthorized, "AUTH_REQUIRED", "authentication required")
		return
	}
	w.Header().Set("Cache-Control", "no-store")
	writeJSON(w, http.StatusOK, map[string]any{
		"user":       user,
		"server_now": b.now().UTC().Format(time.RFC3339),
		"request_id": "req_" + strconvFormat(b.nextRequestID()),
	})
}

func (b *Backend) logout(w http.ResponseWriter, r *http.Request) {
	w.WriteHeader(http.StatusNoContent)
}

func (b *Backend) requireAuth(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		header := strings.TrimSpace(r.Header.Get("Authorization"))
		if !strings.HasPrefix(header, "Bearer ") {
			writeError(w, http.StatusUnauthorized, "AUTH_REQUIRED", "missing bearer token")
			return
		}
		raw := strings.TrimSpace(strings.TrimPrefix(header, "Bearer "))
		user, ok := b.resolveToken(r.Context(), raw)
		if !ok {
			writeError(w, http.StatusUnauthorized, "TOKEN_EXPIRED", "invalid or expired token")
			return
		}
		next.ServeHTTP(w, r.WithContext(withUser(r.Context(), user)))
	})
}

func (b *Backend) resolveToken(ctx context.Context, raw string) (User, bool) {
	b.mu.RLock()
	devID, dev := b.tokens[raw]
	devUser, found := b.users[devID]
	b.mu.RUnlock()
	if dev {
		return devUser, found
	}
	claims, ok := verifyHS256(raw, b.secret)
	if len(b.secret) == 0 || !ok {
		if b.identity != nil {
			return b.identity(ctx, raw)
		}
		return User{}, false
	}
	id, _ := claims["sub"].(string)
	b.mu.RLock()
	user, found := b.users[id]
	b.mu.RUnlock()
	if !found {
		email, _ := claims["email"].(string)
		name, _ := claims["display_name"].(string)
		if name == "" {
			metadata, _ := claims["user_metadata"].(map[string]any)
			name, _ = metadata["display_name"].(string)
		}
		if id == "" || email == "" || name == "" {
			return User{}, false
		}
		return User{ID: id, DisplayName: name, Email: email}, true
	}
	return user, true
}

func (b *Backend) nextRequestID() uint64 {
	b.mu.Lock()
	defer b.mu.Unlock()
	b.requests++
	return b.requests
}

func strconvFormat(n uint64) string {
	if n == 0 {
		return "0"
	}
	var buf [20]byte
	i := len(buf)
	for n > 0 {
		i--
		buf[i] = byte('0' + n%10)
		n /= 10
	}
	return string(buf[i:])
}

func withUser(ctx context.Context, user User) context.Context {
	return context.WithValue(ctx, authContextKey{}, user)
}

func userFromContext(ctx context.Context) (User, bool) {
	user, ok := ctx.Value(authContextKey{}).(User)
	return user, ok
}

func writeJSON(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(body)
}

func writeError(w http.ResponseWriter, status int, code, message string) {
	writeJSON(w, status, map[string]any{
		"error": map[string]any{"code": code, "message": message},
	})
}

func (b *Backend) withCommonHeaders(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Access-Control-Allow-Origin", "*")
		w.Header().Set("Access-Control-Allow-Headers", "Authorization, Content-Type, Idempotency-Key, X-Content-SHA256")
		w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		next.ServeHTTP(w, r)
	})
}

// verifyHS256 verifies a compact JWT signature using the repository's shared
// JWT secret. Normal Supabase deployments can also be fronted by a gateway;
// local and contract tests use deterministic dev tokens above.
func verifyHS256(raw string, secret []byte) (map[string]any, bool) {
	parts := strings.Split(raw, ".")
	if len(parts) != 3 {
		return nil, false
	}
	sig, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil {
		return nil, false
	}
	mac := hmac.New(sha256.New, secret)
	_, _ = mac.Write([]byte(parts[0] + "." + parts[1]))
	if !hmac.Equal(sig, mac.Sum(nil)) {
		return nil, false
	}
	payload, err := base64.RawURLEncoding.DecodeString(parts[1])
	if err != nil {
		return nil, false
	}
	var claims map[string]any
	if err := json.Unmarshal(payload, &claims); err != nil {
		return nil, false
	}
	now := time.Now().Unix()
	if exp, ok := claims["exp"].(float64); ok && int64(exp) <= now {
		return nil, false
	}
	return claims, true
}
