# Liquid Glass UI in Notae

`upstream/` contains Liquid Glass UI sources from [commit a395381](https://github.com/bilalgursen/liquid-glass/tree/a395381966ef43b5bd0ae7c82e391878c74c6182), with the upstream MIT license. `index.jsx` connects those components to Notae's Rails forms and navigation.

Notae refreshes the backdrop in `glass-layer.tsx` and `glass-popup.tsx` when an overlapping scroll container moves. This keeps the glass in step with the workspace's scrolling content.

Run `npm ci` and `npm run build` in this directory to regenerate the committed JavaScript bundle and stylesheet. Rails fingerprints and serves both assets. The bundle loads on demand through the import map.
