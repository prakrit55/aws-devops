package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"
)

func TestHealthHandler(t *testing.T) {
	router := SetupRouter()

	req, err := http.NewRequest(http.MethodGet, "/health", nil)
	if err != nil {
		t.Fatalf("Could not create request: %v", err)
	}

	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, rec.Code)
	}

	var res HealthResponse
	if err := json.NewDecoder(rec.Body).Decode(&res); err != nil {
		t.Fatalf("Failed to decode response: %v", err)
	}

	if res.Status != "UP" {
		t.Errorf("Expected status 'UP', got '%s'", res.Status)
	}
}

func TestRootHandlerHTML(t *testing.T) {
	t.Setenv("ENVIRONMENT", "development")
	router := SetupRouter()

	req, err := http.NewRequest(http.MethodGet, "/", nil)
	if err != nil {
		t.Fatalf("Could not create request: %v", err)
	}

	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, rec.Code)
	}

	contentType := rec.Header().Get("Content-Type")
	if !strings.Contains(contentType, "text/html") {
		t.Errorf("Expected text/html Content-Type, got %s", contentType)
	}

	body := rec.Body.String()
	if !strings.Contains(body, "Enterprise Go CI/CD Pipeline") {
		t.Errorf("Expected dashboard heading in HTML body")
	}
	if !strings.Contains(body, "development") {
		t.Errorf("Expected environment 'development' in HTML body")
	}
	if !strings.Contains(body, "Release v2.0") {
		t.Errorf("Expected 'Release v2.0' in HTML body")
	}
}

func TestRootHandlerJSON(t *testing.T) {
	router := SetupRouter()

	req, err := http.NewRequest(http.MethodGet, "/", nil)
	if err != nil {
		t.Fatalf("Could not create request: %v", err)
	}
	req.Header.Set("Accept", "application/json")

	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, rec.Code)
	}

	var res Response
	if err := json.NewDecoder(rec.Body).Decode(&res); err != nil {
		t.Fatalf("Failed to decode response: %v", err)
	}

	if res.Status != "healthy" {
		t.Errorf("Expected status 'healthy', got '%s'", res.Status)
	}
	if res.Version == "" {
		t.Errorf("Expected non-empty version")
	}
	if res.GoRuntime == "" {
		t.Errorf("Expected non-empty goRuntime")
	}
}

func TestAPIInfoHandler(t *testing.T) {
	router := SetupRouter()

	req, err := http.NewRequest(http.MethodGet, "/api/info", nil)
	if err != nil {
		t.Fatalf("Could not create request: %v", err)
	}

	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, rec.Code)
	}

	var res Response
	if err := json.NewDecoder(rec.Body).Decode(&res); err != nil {
		t.Fatalf("Failed to decode response: %v", err)
	}

	if res.Status != "healthy" {
		t.Errorf("Expected status 'healthy', got '%s'", res.Status)
	}
}

func TestRootHandlerNotFound(t *testing.T) {
	router := SetupRouter()

	req, err := http.NewRequest(http.MethodGet, "/non-existent", nil)
	if err != nil {
		t.Fatalf("Could not create request: %v", err)
	}

	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)

	if rec.Code != http.StatusNotFound {
		t.Errorf("Expected status code %d, got %d", http.StatusNotFound, rec.Code)
	}
}

func TestGetEnv(t *testing.T) {
	key := "TEST_ENV_VAR_UNIT"
	val := "custom_value"

	// Fallback test
	if err := os.Unsetenv(key); err != nil {
		t.Fatalf("failed to unset env: %v", err)
	}
	if got := getEnv(key, "default_val"); got != "default_val" {
		t.Errorf("Expected default_val, got %s", got)
	}

	// Existing env test
	t.Setenv(key, val)
	if got := getEnv(key, "default_val"); got != val {
		t.Errorf("Expected %s, got %s", val, got)
	}
}

func TestNewServer(t *testing.T) {
	srv := NewServer("9090")
	if srv.Addr != ":9090" {
		t.Errorf("Expected server addr :9090, got %s", srv.Addr)
	}
	if srv.Handler == nil {
		t.Errorf("Expected server handler to be configured")
	}
}
