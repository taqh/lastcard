// osascript -l JavaScript set-icon.js <file> <icon>
ObjC.import('AppKit')

function run([file, icon]) {
  const path = p => $.NSURL.fileURLWithPath($(p).stringByStandardizingPath).path
  const image = $.NSImage.alloc.initWithContentsOfFile(path(icon))
  if (image.isNil() || !$.NSWorkspace.sharedWorkspace.setIconForFileOptions(image, path(file), 0))
    throw new Error(`Couldn't set the icon of ${file}`)
}
