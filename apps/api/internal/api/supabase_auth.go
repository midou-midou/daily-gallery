package api

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"
)

// UseSupabaseAuth adds verification for tokens signed with the project's
// asymmetric key. Configure it before serving requests.
func (b *Backend) UseSupabaseAuth(baseURL, anonKey string) {
	base, err := url.Parse(baseURL)
	if err != nil || base.Host == "" || (base.Scheme != "https" && base.Scheme != "http") {
		return
	}
	endpoint := strings.TrimRight(base.String(), "/") + "/auth/v1/user"
	client := &http.Client{
		Timeout: 5 * time.Second,
		CheckRedirect: func(*http.Request, []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}
	b.identity = func(ctx context.Context, token string) (User, bool) {
		req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
		if err != nil {
			return User{}, false
		}
		req.Header.Set("Authorization", "Bearer "+token)
		if anonKey != "" {
			req.Header.Set("apikey", anonKey)
		}
		response, err := client.Do(req)
		if err != nil {
			return User{}, false
		}
		defer response.Body.Close()
		if response.StatusCode != http.StatusOK {
			return User{}, false
		}
		var account struct {
			ID       string `json:"id"`
			Email    string `json:"email"`
			Metadata struct {
				DisplayName string `json:"display_name"`
			} `json:"user_metadata"`
		}
		if err := json.NewDecoder(io.LimitReader(response.Body, 64<<10)).Decode(&account); err != nil {
			return User{}, false
		}
		name := strings.TrimSpace(account.Metadata.DisplayName)
		if account.ID == "" || account.Email == "" || name == "" {
			return User{}, false
		}
		return User{ID: account.ID, Email: account.Email, DisplayName: name}, true
	}
}
