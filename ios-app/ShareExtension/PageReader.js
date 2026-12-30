// Runs in the Safari page that is being shared; the result reaches the extension as a property list.
var ExtensionPreprocessingJS = {
  run(args) {
    args.completionFunction({ url: document.URL, title: document.title, selection: String(getSelection()) });
  },
};
