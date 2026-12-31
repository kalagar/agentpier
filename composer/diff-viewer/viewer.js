// The page of a changes tab. AgentPier calls `showDiffs`; nothing is loaded from the network.
import { CodeView, parsePatchFiles } from '@pierre/diffs';

const root = document.getElementById('root');
const viewer = new CodeView({
  // The page's `color-scheme` picks one.
  theme: { dark: 'pierre-dark', light: 'pierre-light' },
  themeType: 'system',
  diffStyle: 'unified',
  diffIndicators: 'classic',
  hunkSeparators: 'simple',
  overflow: 'wrap',
  disableFileHeader: true,
  // The theme brings its own background.
  unsafeCSS: ':host { --diffs-bg: var(--app-background) }',
  layout: { paddingTop: 0, paddingBottom: 12, gap: 12 },
});
viewer.setup(root);

let shown = null;
let boxes = [];

/** One patch for each box. The place in the text stays while `file` does. */
window.showDiffs = (file, patches) => {
  const last = shown === file ? boxes : [];
  boxes = patches.map((patch, index) => {
    // One that did not change is not drawn again.
    if (last[index]?.patch === patch) return last[index];
    const version = (last[index]?.version ?? 0) + 1;
    const files = parsePatchFiles(patch, { throwOnError: true }).flatMap((parsed) => parsed.files);
    return { patch, version, items: files.map((fileDiff, part) => ({ id: `${file}\n${index}.${part}`, type: 'diff', version, fileDiff })) };
  });
  const items = boxes.flatMap((box) => box.items);
  viewer.setItems(items);
  viewer.render(true); // Now, not with the next frame: a covered window has none.
  if (shown !== file) root.scrollTop = 0;
  shown = file;
  return items.length;
};
