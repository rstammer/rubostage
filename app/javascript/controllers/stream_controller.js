import { Controller } from "@hotwired/stimulus"

// The sound of the stage in the browser, where Sonic Pi runs on a server:
// one switch that fetches the stream over WebRTC (WHEP) and plays it. A
// browser only plays sound after a click, hence a switch and no autoplay.
// The element is kept across page visits, and so is the connection: nothing
// is torn down on disconnect. If the stream breaks while the switch is on,
// for instance as Sonic Pi restarts, it is fetched again. Starting a song
// switches it on as well.
export default class extends Controller {
  static targets = ["button", "lamp", "audio"]
  static values = { url: String }

  // Starting a song switches the sound on with it: whoever presses play
  // wants to hear it, and the press is the click the browser asks for.
  connect() {
    this.played = (event) => {
      const request = event.detail.formSubmission.fetchRequest
      if (request.method.toLowerCase() === "post" && request.url.pathname.endsWith("/playback") && !this.wanted) this.toggle()
    }
    document.addEventListener("turbo:submit-start", this.played)
  }

  disconnect() {
    document.removeEventListener("turbo:submit-start", this.played)
  }

  toggle() {
    this.wanted = !this.wanted
    this.wanted ? this.start() : this.stop()
  }

  async start() {
    this.show("starting")
    const peer = this.peer = new RTCPeerConnection()
    peer.addTransceiver("audio", { direction: "recvonly" })
    peer.ontrack = (event) => {
      this.audioTarget.srcObject = event.streams[0]
      this.audioTarget.play().catch(() => {})
    }
    peer.onconnectionstatechange = () => {
      if (peer !== this.peer) return
      if (peer.connectionState === "connected") this.show("on")
      if (["failed", "disconnected", "closed"].includes(peer.connectionState)) this.retry()
    }

    try {
      await peer.setLocalDescription(await peer.createOffer())
      await this.gathered(peer)
      const response = await fetch(this.urlValue, {
        method: "POST", headers: this.headers, body: peer.localDescription.sdp
      })
      if (!response.ok) throw new Error(`stream answered ${response.status}`)
      await peer.setRemoteDescription({ type: "answer", sdp: await response.text() })
    } catch (_) {
      if (peer === this.peer) this.retry()
    }
  }

  stop() {
    clearTimeout(this.again)
    this.peer?.close()
    this.peer = null
    this.audioTarget.srcObject = null
    this.show("off")
  }

  retry() {
    this.peer?.close()
    this.peer = null
    if (!this.wanted) return this.show("off")

    this.show("starting")
    clearTimeout(this.again)
    this.again = setTimeout(() => { if (this.wanted) this.start() }, 2000)
  }

  // The app's own door to the stream wants the page's token, like any form;
  // a stream server elsewhere would only stumble over it.
  get headers() {
    const headers = { "Content-Type": "application/sdp" }
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    if (token && this.urlValue.startsWith("/")) headers["X-CSRF-Token"] = token
    return headers
  }

  // The offer goes out in one piece, with all its candidates.
  gathered(peer) {
    if (peer.iceGatheringState === "complete") return Promise.resolve()

    return new Promise((resolve) => {
      const done = () => {
        if (peer.iceGatheringState !== "complete") return
        peer.removeEventListener("icegatheringstatechange", done)
        resolve()
      }
      peer.addEventListener("icegatheringstatechange", done)
      setTimeout(resolve, 2000)
    })
  }

  show(state) {
    this.buttonTarget.setAttribute("aria-pressed", state === "on")
    this.lampTarget.classList.toggle("lamp-on", state === "on")
    this.lampTarget.classList.toggle("lamp-blink", state === "starting")
  }
}
