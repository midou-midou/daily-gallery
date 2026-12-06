package main

import (
	"log"
	"net/http"
	"os"
	"time"

	"github.com/midou-midou/daily-gallery/apps/api/internal/api"
)

func main() {
	addr := os.Getenv("API_ADDR")
	if addr == "" {
		port := os.Getenv("API_PORT")
		if port == "" {
			port = "8080"
		}
		addr = ":" + port
	}
	backend := api.New([]byte(os.Getenv("JWT_SECRET")))
	supabaseURL := os.Getenv("SUPABASE_INTERNAL_URL")
	if supabaseURL == "" {
		supabaseURL = os.Getenv("SUPABASE_URL")
	}
	backend.UseSupabaseAuth(supabaseURL, os.Getenv("SUPABASE_ANON_KEY"))
	server := &http.Server{
		Addr:              addr,
		Handler:           backend.Handler(),
		ReadHeaderTimeout: 5 * time.Second,
	}
	log.Printf("Daily Gallery API listening on %s", addr)
	if err := server.ListenAndServe(); err != nil && err != http.ErrServerClosed {
		log.Fatal(err)
	}
}
