# Color by Red for GitHub Pages

This folder contains the browser version of Color by Red. It turns a photo into a pixel coloring puzzle on the device, saves coloring progress in the browser, exports completed pixel art as PNG, and connects to the existing public gallery at `https://colorbyredserver.netlify.app`.

## Put it on GitHub Pages

1. Create a public GitHub repository. For a personal site, name it `YOUR-USERNAME.github.io`. A normal repository also works and gets a URL like `https://YOUR-USERNAME.github.io/REPOSITORY/`.
2. Upload the contents of this folder to the repository’s main branch. Keep `index.html` at the repository root.
3. In the repository, open **Settings → Pages**. Under **Build and deployment**, select **Deploy from a branch**, choose the `main` branch and `/ (root)`, then save.
4. Wait for GitHub Pages to publish. Open the displayed `github.io` link in Safari on the iPad.
5. To put it on the Home Screen, use Safari’s **Share → Add to Home Screen**. Turn on **Open as Web App** if that option appears.

## Gallery service

The web app uses Netlify Functions for the shared gallery. The app bundle is static and can be hosted on GitHub Pages; uploads and gallery images remain in Netlify Blobs. The Netlify Functions in `../Color-by-Red-Netlify/netlify/functions` include CORS support for secure `github.io` origins. Deploy those function changes to the existing Netlify site before using gallery upload and image coloring from the GitHub Pages app.

Local photo conversion, coloring, progress saving, hints, undo, confetti, and PNG export work in the browser. The app does not require Xcode or Developer Mode.
