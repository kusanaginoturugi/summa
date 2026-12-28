import { Controller } from "@hotwired/stimulus"

// textarea の行数を「中身の行数 + 1」に合わせる。折り返しも1行と数える。
export default class extends Controller {
  connect() {
    this.resize()
  }

  resize() {
    const textarea = this.element
    const scrollX = window.scrollX
    const scrollY = window.scrollY

    // min-height やスクロールバーの幅が計測に影響しないよう一時的に外す
    textarea.style.height = "auto"
    textarea.style.minHeight = "0"
    textarea.style.overflowY = "hidden"

    textarea.rows = 2
    const twoRowsHeight = textarea.clientHeight
    textarea.rows = 1
    const oneRowHeight = textarea.clientHeight
    const lineHeight = twoRowsHeight - oneRowHeight

    if (lineHeight > 0) {
      const extraLines = Math.round((textarea.scrollHeight - oneRowHeight) / lineHeight)
      textarea.rows = 1 + extraLines + 1
    } else {
      textarea.rows = textarea.value.split("\n").length + 1
    }

    textarea.style.height = ""
    textarea.style.minHeight = ""
    textarea.style.overflowY = ""

    // 計測中に縮んだ分でページのスクロール位置がずれるのを戻す
    window.scrollTo(scrollX, scrollY)
  }
}
