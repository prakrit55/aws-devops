package main

import (
	"log"
	"net/http"
)

func main() {
	port := getEnv("PORT", "8080")
	server := NewServer(port)

	log.Printf("Starting Go application on port :%s", port)
	if err := server.ListenAndServe(); err != nil && err != http.ErrServerClosed {
		log.Fatalf("Server failed to start: %v", err)
	}
}
