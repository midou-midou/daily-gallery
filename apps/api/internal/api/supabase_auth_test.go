package api

import (
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestBootstrapAcceptsOnlyVerifiedSupabaseIdentity(t *testing.T) {
	supabase := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/auth/v1/user" || r.Header.Get("apikey") != "anon" ||
			r.Header.Get("Authorization") != "Bearer verified-access-token" {
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		fmt.Fprint(w, `{"id":"account","email":"test@example.com","user_metadata":{"display_name":"Test user"}}`)
	}))
	defer supabase.Close()

	backend := New(nil)
	backend.UseSupabaseAuth(supabase.URL, "anon")
	handler := backend.Handler()
	for token, status := range map[string]int{"verified-access-token": 200, "rejected-token": 401} {
		req := httptest.NewRequest(http.MethodGet, "/v1/me/bootstrap", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		handler.ServeHTTP(rec, req)
		if rec.Code != status {
			t.Fatalf("status for %q = %d, want %d: %s", token, rec.Code, status, rec.Body.String())
		}
	}
}
