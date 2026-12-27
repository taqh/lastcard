// osascript -l JavaScript make-alias.js <target> <alias path>
ObjC.import('Foundation')

function run([target, path]) {
  const error = Ref()
  const url = p => $.NSURL.fileURLWithPath($(p).stringByStandardizingPath)
  const options = $.NSURLBookmarkCreationSuitableForBookmarkFile
  const bookmark = url(target).bookmarkDataWithOptionsIncludingResourceValuesForKeysRelativeToURLError(options, $(), $(), error)
  if (bookmark.isNil()) throw new Error(`Couldn't make an alias to ${target}: ${error[0].localizedDescription.js}`)
  if (!$.NSURL.writeBookmarkDataToURLOptionsError(bookmark, url(path), options, error))
    throw new Error(`Couldn't write ${path}: ${error[0].localizedDescription.js}`)
}
