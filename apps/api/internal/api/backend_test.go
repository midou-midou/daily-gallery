package api

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestHealthIsAnonymous(t *testing.T) {
	rec := httptest.NewRecorder()
	New(nil).Handler().ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/v1/health", nil))
	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200", rec.Code)
	}
}

func TestBootstrapRequiresBearer(t *testing.T) {
	rec := httptest.NewRecorder()
	New(nil).Handler().ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/v1/me/bootstrap", nil))
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("status = %d, want 401", rec.Code)
	}
}

func TestBootstrapReturnsCurrentIdentity(t *testing.T) {
	req := httptest.NewRequest(http.MethodGet, "/v1/me/bootstrap", nil)
	req.Header.Set("Authorization", "Bearer dev-alice")
	rec := httptest.NewRecorder()
	New(nil).Handler().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
	}
	if got := rec.Header().Get("Cache-Control"); got != "no-store" {
		t.Fatalf("Cache-Control = %q, want no-store", got)
	}
	var body struct {
		User User `json:"user"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatal(err)
	}
	if body.User.DisplayName != "Alice" || body.User.Email != "alice@example.com" {
		t.Fatalf("unexpected user: %+v", body.User)
	}
}

func TestTwoAccountsAreIsolated(t *testing.T) {
	backend := New(nil)
	for token, want := range map[string]string{"dev-alice": "Alice", "dev-bob": "Bob"} {
		req := httptest.NewRequest(http.MethodGet, "/v1/me/bootstrap", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		backend.Handler().ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("%s status = %d", token, rec.Code)
		}
		var body struct {
			User User `json:"user"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatal(err)
		}
		if body.User.DisplayName != want {
			t.Fatalf("%s got %q, want %q", token, body.User.DisplayName, want)
		}
	}
}

func TestSharingControlsRoundTripAndRevisionGuard(t *testing.T) {
	backend := New(nil)
	spaceID := "33333333-3333-4333-8333-333333333333"

	patch := httptest.NewRequest(
		http.MethodPatch,
		"/v1/spaces/"+spaceID+"/sharing",
		strings.NewReader(`{"expected_revision":1,"paused":true,"auto_location":true}`),
	)
	patch.Header.Set("Authorization", "Bearer dev-alice")
	patch.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	backend.Handler().ServeHTTP(rec, patch)
	if rec.Code != http.StatusOK {
		t.Fatalf("patch status = %d, body = %s", rec.Code, rec.Body.String())
	}
	var state SharingState
	if err := json.Unmarshal(rec.Body.Bytes(), &state); err != nil {
		t.Fatal(err)
	}
	if !state.Paused || !state.AutoLocation || state.Revision != 2 {
		t.Fatalf("unexpected sharing state: %+v", state)
	}

	stale := httptest.NewRequest(
		http.MethodPatch,
		"/v1/spaces/"+spaceID+"/sharing",
		strings.NewReader(`{"expected_revision":1,"paused":false}`),
	)
	stale.Header.Set("Authorization", "Bearer dev-alice")
	rec = httptest.NewRecorder()
	backend.Handler().ServeHTTP(rec, stale)
	if rec.Code != http.StatusConflict {
		t.Fatalf("stale patch status = %d, want 409", rec.Code)
	}

	get := httptest.NewRequest(http.MethodGet, "/v1/spaces/"+spaceID+"/sharing", nil)
	get.Header.Set("Authorization", "Bearer dev-alice")
	rec = httptest.NewRecorder()
	backend.Handler().ServeHTTP(rec, get)
	if err := json.Unmarshal(rec.Body.Bytes(), &state); err != nil {
		t.Fatal(err)
	}
	if !state.Paused || state.Revision != 2 {
		t.Fatalf("sharing state did not persist: %+v", state)
	}
}

func TestSpacesListRequiresAuthentication(t *testing.T) {
	rec := httptest.NewRecorder()
	New(nil).Handler().ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/v1/spaces", nil))
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("status = %d, want 401", rec.Code)
	}
}

func TestAuthenticatedSpaceControls(t *testing.T) {
	req := httptest.NewRequest(http.MethodGet, "/v1/spaces", nil)
	req.Header.Set("Authorization", "Bearer dev-alice")
	rec := httptest.NewRecorder()
	New(nil).Handler().ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d", rec.Code)
	}
	var body struct {
		Items []Space `json:"items"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatal(err)
	}
	if len(body.Items) != 1 || body.Items[0].Name != "Weekend cabin" {
		t.Fatalf("unexpected spaces: %+v", body.Items)
	}
}

func TestJoinByInviteLinkAndRejectResetToken(t *testing.T) {
	handler := New(nil).Handler()
	request := func(method, path, token, body string, status int) []byte {
		t.Helper()
		req := httptest.NewRequest(method, path, strings.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		handler.ServeHTTP(rec, req)
		if rec.Code != status {
			t.Fatalf("%s %s = %d, want %d: %s", method, path, rec.Code, status, rec.Body.String())
		}
		return rec.Body.Bytes()
	}

	var space Space
	if err := json.Unmarshal(request("POST", "/v1/spaces", "dev-alice", `{"name":"Invite test"}`, 201), &space); err != nil {
		t.Fatal(err)
	}
	path := "/v1/spaces/" + space.ID + "/invite"
	var invite Invite
	if err := json.Unmarshal(request("GET", path, "dev-alice", "", 200), &invite); err != nil {
		t.Fatal(err)
	}
	token, ok := strings.CutPrefix(invite.Link, inviteLinkPrefix)
	if !ok || token == "" {
		t.Fatalf("unexpected invite link %q", invite.Link)
	}
	body := `{"token":"` + token + `"}`
	var result struct {
		Space Space `json:"space"`
	}
	if err := json.Unmarshal(request("POST", "/v1/memberships/join", "dev-bob", body, 200), &result); err != nil {
		t.Fatal(err)
	}
	if result.Space.ID != space.ID {
		t.Fatalf("joined space = %q, want %q", result.Space.ID, space.ID)
	}
	request("POST", path+"/reset", "dev-alice", "", 201)
	request("POST", "/v1/memberships/join", "dev-bob", body, 404)
}
