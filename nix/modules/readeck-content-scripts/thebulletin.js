// thebulletin.org: the built-in site rule points at #body-copy, which the
// site no longer has, and its fallback (div[@role="document"]) now matches a
// container holding only CSS, so nothing is extracted. The article text
// follows #fl-bl-pre-content (share buttons and audio player), so take its
// parent and strip it.
exports.priority = 20

exports.isActive = function () {
  return $.domain == "thebulletin.org"
}

exports.setConfig = function (config) {
  config.bodySelectors = ['//div[@id="fl-bl-pre-content"]/..']
  config.stripIdOrClass.push("fl-bl-pre-content")
}
