package org.lwjgl.opengl;

import java.nio.ByteBuffer;

import org.lwjgl.BufferUtils;
import org.lwjgl.LWJGLException;

/**
 * Kostka: what a context's framebuffer must have. The handle holds, as native ints, the depth, stencil and
 * alpha bits the game asked for (ios_context.m reads them). Keeps the name of the Mac OS X class.
 */
abstract class MacOSXPeerInfo extends PeerInfo {
	static final int HANDLE_SIZE = 16;

	MacOSXPeerInfo(PixelFormat pixel_format, ContextAttribs attribs, boolean use_display_bpp, boolean support_window, boolean support_pbuffer, boolean double_buffered) throws LWJGLException {
		super(BufferUtils.createByteBuffer(HANDLE_SIZE));
		ByteBuffer handle = getHandle();
		handle.putInt(0, pixel_format.getDepthBits());
		handle.putInt(4, pixel_format.getStencilBits());
		handle.putInt(8, pixel_format.getAlphaBits());
		handle.putInt(12, pixel_format.getSamples());
	}
}
