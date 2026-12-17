{{flutter_js}}
{{flutter_build_config}}

// The published index carries a content-derived release ID in this script URL.
// The JS entrypoint uses the same ID; no persistent offline application cache.
{
const release = new URL(document.currentScript.src).searchParams.get('release');
if (release && /^[a-f0-9]{64}$/.test(release)) {
  for (const build of _flutter.buildConfig.builds) {
    if (build.mainJsPath === 'main.dart.js') {
      build.mainJsPath = 'main.dart.js?release=' + release;
    }
  }
}
}
_flutter.loader.load();
