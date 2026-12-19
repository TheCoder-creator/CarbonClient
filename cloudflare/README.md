# Switching CarbonClient builds

The root and /index.html serve the CarbonClient launcher. The launcher tries once to open a new about:blank tab and starts the verified loader in that tab's own document. If automatic popups are blocked, use **Launch game** or **Play in this tab**. The /play route serves the original loader directly. Browser settings control whether a popup opens in a new tab or window.

Deploy worker.mjs as the main module with launcher.mjs and sounds.mjs alongside it. Keep the existing GAME binding and cross-origin isolation headers. The launcher needs no game rebuild.

The production Worker is read-only. It uses the existing GAME KV binding. Only the Cloudflare account can publish. Never place a Cloudflare token in the repository or browser.

1. Download and unpack the successful cloudflare-pages artifact into a new directory, for example pub9. Keep a copy of the original v3 build in pub8 for the local checks.
2. From the repository root run `python3 cloudflare/prepare.py pub9 upload9 pub8` with a new output directory. This verifies the SHA-256 digest in the loader, reuses identical v3 pieces and prints the 16-character release ID. Omit pub8 from this command to prepare a standalone build.
3. Run `node cloudflare/verify.mjs pub9 upload9 pub8`. To stage the build, upload the binary pieces in upload9 to GAME under their exact filenames. Keep the v3 pieces in place. Write release.json as the value of `carbon:release:<id>` only after the pieces are present. Release keys are immutable. Allow KV to propagate before testing.
4. Compare every public .bin download with pub9 byte for byte. The versioned URLs work before switching the homepage. Test gameplay in the browser before switching.
5. Set `carbon:current` to the plain release ID, without quotes. This is the only change needed to activate a prepared version. Compare /play with pub9/index.html after propagation. Test the homepage with popups both enabled and blocked.

For rollback set the same key to the prior release ID, or delete the key to serve the built-in v3 loader. Keep prior versions in KV for users still loading them. The code in worker.mjs needs to be installed only once per Worker implementation change. Gameplay edits still need a GitHub build.


## Local sound import

Open /sounds and choose an Eaglercraft 26.2 offline HTML or ZIP. You can also select sounds.epk together with assets.epk or sounds.json. Processing stays in the browser. The page reads EPK v2 archives and ZIP entries without running embedded scripts. It creates a resource pack from Ogg recordings referenced by the supplied event list. Missing events keep the default sounds. In CarbonClient use Options → Resource Packs → Import Pack, select the generated ZIP, move it to Selected and press Done. This changes audio for that browser only.
