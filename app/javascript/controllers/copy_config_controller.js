import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "label", "button"]

  copy() {
    const text = this.contentTarget.textContent
    navigator.clipboard.writeText(text).then(() => {
      this.labelTarget.textContent = "Скопировано"
      this.buttonTarget.classList.add("text-emerald-600", "border-emerald-300")
      setTimeout(() => {
        this.labelTarget.textContent = "Копировать"
        this.buttonTarget.classList.remove("text-emerald-600", "border-emerald-300")
      }, 2000)
    })
  }
}
