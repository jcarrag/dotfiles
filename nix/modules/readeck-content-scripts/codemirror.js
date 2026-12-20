// Code shown in a CodeMirror 6 editor (Pluto.jl notebooks, some docs sites) is
// a stack of div.cm-line elements, not a <pre>, so readability turns each line
// into a paragraph and drops the indentation. Swap each editor for a plain
// <pre><code> holding its lines.
exports.priority = 20

exports.isActive = function () {
  return true
}

exports.documentReady = function (document) {
  for (const editor of document.querySelectorAll(".cm-editor")) {
    const content = editor.querySelector(".cm-content")
    if (!content) {
      continue
    }
    const lines = content.querySelectorAll(".cm-line").map((l) => l.textContent)
    const pre = document.createElement("pre")
    const code = document.createElement("code")
    code.appendChild(document.createTextNode(lines.join("\n")))
    pre.appendChild(code)
    editor.replaceWith(pre)
  }
}
