package main

import (
	"encoding/json"
	"html/template"
	"log"
	"net/http"
	"os"
	"runtime"
	"strings"
	"time"
)

type Response struct {
	Status      string `json:"status"`
	Message     string `json:"message"`
	Version     string `json:"version"`
	Environment string `json:"environment"`
	Hostname    string `json:"hostname"`
	GoRuntime   string `json:"goRuntime"`
}

type HealthResponse struct {
	Status string `json:"status"`
}

type dashboardData struct {
	Status      string
	Message     string
	Version     string
	Environment string
	Hostname    string
	GoRuntime   string
	IsProd      bool
}

const dashboardHTML = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Enterprise Go CI/CD — {{.Environment}}</title>
  <style>
    :root {
      --bg: #0b1020;
      --card: rgba(17, 24, 39, 0.82);
      --border: rgba(148, 163, 184, 0.18);
      --text: #f8fafc;
      --muted: #94a3b8;
      --accent: {{if .IsProd}}#38bdf8{{else}}#f59e0b{{end}};
      --accent-soft: {{if .IsProd}}rgba(56, 189, 248, 0.14){{else}}rgba(245, 158, 11, 0.14){{end}};
      --green: #22c55e;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      min-height: 100vh;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background:
        radial-gradient(circle at 15% 20%, rgba(56, 189, 248, 0.16), transparent 40%),
        radial-gradient(circle at 85% 80%, rgba(168, 85, 247, 0.14), transparent 40%),
        var(--bg);
      color: var(--text);
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 24px;
    }
    .card {
      width: 100%;
      max-width: 720px;
      background: var(--card);
      backdrop-filter: blur(16px);
      border: 1px solid var(--border);
      border-radius: 20px;
      padding: 36px;
      box-shadow: 0 24px 60px rgba(0, 0, 0, 0.45);
    }
    .header {
      display: flex;
      align-items: center;
      justify-content: space-between;
      flex-wrap: wrap;
      gap: 12px;
      margin-bottom: 24px;
    }
    .env-badge {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      padding: 6px 14px;
      border-radius: 999px;
      font-size: 12px;
      font-weight: 700;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      color: var(--accent);
      background: var(--accent-soft);
      border: 1px solid var(--accent);
    }
    .status-pill {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      font-size: 13px;
      color: #86efac;
      background: rgba(34, 197, 94, 0.12);
      border: 1px solid rgba(34, 197, 94, 0.35);
      padding: 6px 14px;
      border-radius: 999px;
    }
    .dot {
      width: 8px;
      height: 8px;
      border-radius: 50%;
      background: var(--green);
      box-shadow: 0 0 10px var(--green);
      animation: pulse 1.8s infinite;
    }
    @keyframes pulse {
      0%, 100% { opacity: 1; transform: scale(1); }
      50% { opacity: 0.45; transform: scale(1.25); }
    }
    h1 {
      font-size: 28px;
      font-weight: 700;
      margin-bottom: 10px;
      letter-spacing: -0.02em;
    }
    .subtitle {
      color: var(--muted);
      font-size: 15px;
      line-height: 1.6;
      margin-bottom: 28px;
    }
    .grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(190px, 1fr));
      gap: 14px;
      margin-bottom: 28px;
    }
    .metric {
      background: rgba(15, 23, 42, 0.65);
      border: 1px solid var(--border);
      border-radius: 14px;
      padding: 16px;
    }
    .metric-label {
      font-size: 11px;
      text-transform: uppercase;
      letter-spacing: 0.08em;
      color: var(--muted);
      margin-bottom: 6px;
    }
    .metric-value {
      font-size: 16px;
      font-weight: 600;
      word-break: break-all;
    }
    .actions {
      display: flex;
      flex-wrap: wrap;
      gap: 12px;
      align-items: center;
    }
    .btn {
      cursor: pointer;
      border: 1px solid var(--border);
      background: rgba(30, 41, 59, 0.9);
      color: var(--text);
      padding: 10px 16px;
      border-radius: 10px;
      font-size: 14px;
      font-weight: 600;
      text-decoration: none;
      transition: transform 0.15s ease, border-color 0.15s ease;
    }
    .btn:hover {
      transform: translateY(-1px);
      border-color: var(--accent);
    }
    .btn-primary {
      background: var(--accent);
      color: #0b1020;
      border-color: var(--accent);
    }
    #health-result {
      font-size: 13px;
      color: var(--muted);
      margin-left: auto;
    }
  </style>
</head>
<body>
  <main class="card">
    <div class="header">
      <span class="env-badge">{{.Environment}} {{if .IsProd}}· Blue/Green{{else}}· Rolling{{end}}</span>
      <span class="status-pill"><span class="dot"></span> {{.Status}}</span>
    </div>
    <h1>Enterprise Go CI/CD Pipeline</h1>
    <p class="subtitle">{{.Message}}</p>
    <section class="grid">
      <div class="metric">
        <div class="metric-label">Environment</div>
        <div class="metric-value">{{.Environment}}</div>
      </div>
      <div class="metric">
        <div class="metric-label">Version</div>
        <div class="metric-value">{{.Version}}</div>
      </div>
      <div class="metric">
        <div class="metric-label">Container Task</div>
        <div class="metric-value">{{.Hostname}}</div>
      </div>
      <div class="metric">
        <div class="metric-label">Go Runtime</div>
        <div class="metric-value">{{.GoRuntime}}</div>
      </div>
    </section>
    <div class="actions">
      <button class="btn btn-primary" type="button" onclick="checkHealth()">Ping /health</button>
      <a class="btn" href="/api/info">View JSON (/api/info)</a>
      <span id="health-result">Ready</span>
    </div>
  </main>
  <script>
    async function checkHealth() {
      const el = document.getElementById('health-result');
      el.textContent = 'Checking...';
      try {
        const res = await fetch('/health');
        const data = await res.json();
        el.textContent = '/health -> ' + res.status + ' (' + data.status + ')';
      } catch (err) {
        el.textContent = 'Health check failed';
      }
    }
  </script>
</body>
</html>`

var dashboardTemplate = template.Must(template.New("dashboard").Parse(dashboardHTML))

func getEnv(key, fallback string) string {
	if val := os.Getenv(key); val != "" {
		return val
	}
	return fallback
}

func buildAppResponse() Response {
	hostname, err := os.Hostname()
	if err != nil || hostname == "" {
		hostname = "unknown"
	}
	return Response{
		Status:      "healthy",
		Message:     "Welcome to Release v2.0 — ECS Blue/Green & Rolling Deployment!",
		Version:     getEnv("APP_VERSION", "2.0.0"),
		Environment: getEnv("ENVIRONMENT", "production"),
		Hostname:    hostname,
		GoRuntime:   runtime.Version(),
	}
}

func writeJSON(w http.ResponseWriter, statusCode int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(statusCode)
	if err := json.NewEncoder(w).Encode(payload); err != nil {
		log.Printf("Error encoding JSON response: %v", err)
	}
}

func RootHandler(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path != "/" {
		http.NotFound(w, r)
		return
	}

	res := buildAppResponse()
	if strings.Contains(r.Header.Get("Accept"), "application/json") {
		writeJSON(w, http.StatusOK, res)
		return
	}

	data := dashboardData{
		Status:      res.Status,
		Message:     res.Message,
		Version:     res.Version,
		Environment: res.Environment,
		Hostname:    res.Hostname,
		GoRuntime:   res.GoRuntime,
		IsProd:      strings.EqualFold(res.Environment, "production"),
	}

	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.WriteHeader(http.StatusOK)
	if err := dashboardTemplate.Execute(w, data); err != nil {
		log.Printf("Error rendering dashboard template: %v", err)
	}
}

func APIInfoHandler(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, buildAppResponse())
}

func HealthHandler(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, HealthResponse{Status: "UP"})
}

func SetupRouter() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/", RootHandler)
	mux.HandleFunc("/api/info", APIInfoHandler)
	mux.HandleFunc("/health", HealthHandler)
	return mux
}

func NewServer(port string) *http.Server {
	return &http.Server{
		Addr:         ":" + port,
		Handler:      SetupRouter(),
		ReadTimeout:  5 * time.Second,
		WriteTimeout: 10 * time.Second,
	}
}
