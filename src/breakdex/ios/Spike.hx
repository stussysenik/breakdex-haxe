package breakdex.ios;

import breakdex.Out;
import breakdex.ios.Frame.DrawCmd;

/**
	M5-lite: the iOS entry point, and the one place that knows hxcpp needs help
	reaching an arm64 simulator.

	`@:buildXml` *appends* `-arch arm64` to the iPhoneSim compiler. hxcpp 4.3.2's
	`iphonesim-toolchain.xml` emits only `-arch i386` / `-arch x86_64` and has no
	`HXCPP_ARM64` branch, so without this line the archive cannot link into any
	simulator on an Apple Silicon host (D-V15). Appending is safe because
	hxcpp's `case "compiler"` calls `createCompiler(el, mCompiler)` — a second
	`<compiler>` element extends the first rather than replacing it, so the
	sysroot and version-min the toolchain set are preserved. clang turns the two
	`-arch` flags into a universal object, which is why the unwanted x86_64 slice
	does not have to be removed (repo-locally, it cannot be).

	The build line must also pass `-D NO_PRECOMPILED_HEADERS`: clang refuses
	precompiled-header output when more than one architecture is present.
**/
@:buildXml('<compiler id="iPhoneSim"><flag value="-arch"/><flag value="arm64"/></compiler>')
class Spike {
	/**
		One hardcoded frame. Nothing derives it — deriving a frame from real
		state is M3, and a spike that grew a projection would stop being a spike.
	**/
	public static function frame():Frame {
		return {
			w: 390,
			h: 844,
			cmds: [
				DRect(0, 0, 390, 844, "#0B0D12"),
				DRect(0, 0, 390, 120, "#1F5EFF"),
				DText(20, 76, 28, "Breakdex", "#FFFFFF"),
				DRect(20, 148, 350, 96, "#151922"),
				DText(36, 190, 18, "Windmill", "#FFFFFF"),
				DText(36, 216, 13, "MASTERY", "#4CC38A"),
				DRect(20, 260, 350, 96, "#151922"),
				DText(36, 302, 18, "Flare", "#FFFFFF"),
				DText(36, 328, 13, "LEARNING", "#F0B429"),
				DText(20, 400, 13, "haxe -> hxcpp -> arm64 sim", "#8A93A6")
			]
		};
	}

	static function main() {
		Out.println(Frame.ser(frame()));
	}
}
