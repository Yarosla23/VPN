import { Controller } from "@hotwired/stimulus"

// Manages real-time server status polling via background ping jobs.
// Usage:
//   data-controller="server-ping"
//   data-server-ping-ping-url-value="<ping path>"
//   data-server-ping-status-url-value="<status path>"
//   data-server-ping-auto-value="true"          (optional, default false)
//   data-server-ping-poll-interval-value="5000" (optional, default 5000ms)
export default class extends Controller {
  static values = {
    pingUrl:      String,
    statusUrl:    String,
    auto:         { type: Boolean, default: false },
    pollInterval: { type: Number,  default: 5000 }
  }

  connect() {
    if (this.autoValue && this.pingUrlValue) {
      this.triggerPing()
      this.startPolling()
    }
  }

  disconnect() {
    this.stopPolling()
  }

  // Called by manual "Ping" button via data-action="server-ping#triggerPing"
  triggerPing(event) {
    event?.preventDefault()
    this._post(this.pingUrlValue)
    // Start polling to pick up the result once the job runs
    this.stopPolling()
    this.startPolling()
  }

  // ─── private ─────────────────────────────────────────────────────────────

  startPolling() {
    this.pollTimer = setInterval(() => this._get(this.statusUrlValue), this.pollIntervalValue)
  }

  stopPolling() {
    clearInterval(this.pollTimer)
  }

  _post(url) {
    fetch(url, {
      method: "POST",
      headers: this._turboHeaders()
    }).then(r => r.text()).then(html => this._render(html))
      .catch(() => {})
  }

  _get(url) {
    fetch(url, {
      method: "GET",
      headers: this._turboHeaders()
    }).then(r => r.text()).then(html => this._render(html))
      .catch(() => {})
  }

  _render(html) {
    if (html?.trim()) {
      window.Turbo?.renderStreamMessage(html)
    }
  }

  _turboHeaders() {
    return {
      "Accept": "text/vnd.turbo-stream.html",
      "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content ?? ""
    }
  }
}
