package org.lwjgl.opengl;

import org.lwjgl.LWJGLException;

/** Kostka: iOS has no pbuffers (MacOSXDisplay reports none; games render to framebuffer objects) */
final class MacOSXPbufferPeerInfo extends MacOSXPeerInfo {
	MacOSXPbufferPeerInfo(int width, int height, PixelFormat pixel_format, ContextAttribs attribs) throws LWJGLException {
		super(pixel_format, attribs, false, false, true, false);
		throw new LWJGLException("Pbuffers are not supported");
	}

	protected void doLockAndInitHandle() throws LWJGLException {
	}

	protected void doUnlock() throws LWJGLException {
	}
}
