package org.lwjgl.opengl;

import org.lwjgl.LWJGLException;

/** Kostka: the Display's pixel format on iOS (the window itself is the Display's, not the peer's) */
final class MacOSXDisplayPeerInfo extends MacOSXPeerInfo {
	MacOSXDisplayPeerInfo(PixelFormat pixel_format, ContextAttribs attribs) throws LWJGLException {
		super(pixel_format, attribs, true, true, false, true);
	}

	protected void doLockAndInitHandle() throws LWJGLException {
	}

	protected void doUnlock() throws LWJGLException {
	}
}
