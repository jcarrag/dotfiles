self: super:

{
  # Readeck never checks whether a page is already saved: the extension, the API and
  # the importer (unless told to ignore duplicates) each add another bookmark. Saving a
  # page again because the first copy failed to extract leaves the broken copy behind.
  # The patch runs after every extraction: other loaded bookmarks with the same url
  # (ignoring scheme, "www.", trailing slash and fragment) are merged into the best copy
  # (an article, then no error, then most words, then the oldest) and deleted. The kept copy gets all their labels, flags, reading progress,
  # notes and the earliest creation date; a copy with annotations is never deleted.
  # Built from unstable's readeck (26.05 ships 0.19).
  readeck-dedupe = super.unstable.readeck.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ../modules/patches/readeck-dedupe-best-copy.patch ];
  });
}
