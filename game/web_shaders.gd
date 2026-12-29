class_name WebShaders
extends RefCounted
## Web build only: makes the browser prepare the shaders much faster, and times them for the
## browser's console.
##
## Why: a browser keeps no shaders from one visit to the next, so each load prepares them all, and the page
## stands still for each one. Godot 4.8 first prepares every material in versions for all kinds of light at
## once (its default specialization), which nothing is drawn with: a thing with no baked light, and no area
## light near it, always gets a version without them, and the game has neither. On Windows, where browsers go
## through Direct3D, those cost over 2 s for each material, nearly all of it for area lights. start() has the
## page put an empty shader in their place. Everything that is drawn keeps the shader Godot wrote.
##
## The console gets a line for each shader that took long and, from report(), the total.
##
## Drop it in: call start() before the first scene with materials is loaded (TitleStart does), and
## report() when loading is done (LoadingScreen does). Both do nothing outside a web build. After a Godot update,
## look whether STR_DEFAULT is still how such a shader starts (drivers/gles3/shaders/scene.glsl, its
## specializations): if not, nothing is changed, only slow again, and report() says 0 left out. A LightmapGI
## or an AreaLight3D in the game could need this gone.

## What the all-lights versions start with, and nothing else does.
const STR_DEFAULT := "#define DISABLE_REFLECTION_PROBE\\n#define USE_RADIANCE_MAP\\n#define BASE_PASS\\n#define APPLY_TONEMAPPING\\n"
## Shaders that take longer than this get a line of their own (ms).
const INT_SLOW := 250

const STR_PAGE := """
(function () {
	if (window.snowTrainShaders || !window.WebGL2RenderingContext) { return; }
	const say = window.snowTrainShaders = { count: 0, left: 0, ms: 0, slowest: 0 };
	const gl = WebGL2RenderingContext.prototype;
	const source = gl.shaderSource, link = gl.linkProgram, ask = gl.getProgramParameter;
	const version = '#version 300 es\\n', unused = version + '%s';
	const emptyVertex = version + 'void main() { gl_Position = vec4(0.0); }';
	const emptyFragment = version + 'precision highp float; out vec4 colour; void main() { colour = vec4(0.0); }';
	gl.shaderSource = function (shader, code) {
		if (code.startsWith(unused) && code.slice(unused.length, unused.length + 2000).indexOf('#define DISABLE_LIGHT') < 0) {
			code = this.getShaderParameter(shader, this.SHADER_TYPE) === this.VERTEX_SHADER ? emptyVertex : emptyFragment;
			say.left += 0.5;
		}
		source.call(this, shader, code);
	};
	let since = 0, waiting = null;
	gl.linkProgram = function (program) {
		since = performance.now();
		waiting = program;
		link.call(this, program);
	};
	gl.getProgramParameter = function (program, what) {
		const answer = ask.call(this, program, what);
		if (program === waiting && what === this.LINK_STATUS) {
			const took = performance.now() - since;
			waiting = null;
			say.count += 1;
			say.ms += took;
			say.slowest = Math.max(say.slowest, took);
			if (took > %d) { console.log('[SnowTrain] shader ' + say.count + ' took ' + (took / 1000).toFixed(2) + ' s'); }
		}
		return answer;
	};
})();
"""


static func start() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(STR_PAGE % [STR_DEFAULT, INT_SLOW], true)


## How many shaders were prepared so far, and how long the page stood still for them.
static func report() -> void:
	if not OS.has_feature("web"):
		return
	var strTold := str(JavaScriptBridge.eval("(function () { const s = window.snowTrainShaders; return s ? s.count + ' shaders in ' + (s.ms / 1000).toFixed(1) + ' s, the slowest ' + (s.slowest / 1000).toFixed(2) + ' s, ' + s.left + ' left out' : 'not timed'; })()", true))
	print("[SnowTrain] shaders so far: %s" % strTold)
