# Part 19 results: places in long files, and code colors for PHP, YAML, SQL, Go, Java, XML, C and C++

## Check list

"Linux" is a test of `NibtreeCode` in job H, against what the current app colors in the same sample. "Library" is a test
of `ui/swift` on macOS, "scene" a picture of the native app: both run on macOS only.

Places in long files:

- [ ] A file of 4000 and of 14,000 lines opens as fast as in part 17, plain and colored: library, macOS.
- [ ] After a jump the line that is drawn at the top is the one that was asked for: library, macOS, from a picture.
- [ ] It is still that line after new colors, and after lines came above it: library, macOS.
- [ ] The editors are drawn in the split area: scenes, macOS.

Colors:

- [ ] A file of each language has the colors of the current app: Linux.
- [ ] A string or a comment that never ends colors to where the web does: Linux, the end of each sample.
- [ ] Broken code of every kind keeps the editor going: Linux, each sample cut at every place, and random pieces.
- [ ] Brackets in brackets, 3000 deep: Linux.
- [ ] A file of 20,000 lines takes a time that grows with its length: Linux.
- [ ] It is colored away from the main thread: as before, `NCodeEditorStore`; not tried again.
- [ ] Typing in the middle of a comment block: not tried.
- [ ] Cmd+/ in a file of the new languages: not tried.
- [ ] Light and dark: the match with ui/web, macOS.
