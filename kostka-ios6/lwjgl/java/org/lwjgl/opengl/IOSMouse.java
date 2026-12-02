package org.lwjgl.opengl;

import java.nio.ByteBuffer;
import java.nio.IntBuffer;

import org.lwjgl.input.Mouse;

/**
 * Kostka: the mouse made of touches. The native side sends positions while the mouse is free (menus) and
 * movements while it is grabbed (looking around in a game); this keeps LWJGL's mouse state and event queue.
 */
final class IOSMouse extends EventQueue {
	static final int NUM_BUTTONS = 3;

	private final ByteBuffer event = ByteBuffer.allocate(Mouse.EVENT_SIZE);
	private final byte[] buttons = new byte[NUM_BUTTONS];
	private final int width;
	private final int height;
	private boolean grabbed;
	private int last_x;
	private int last_y;
	private int accum_dx;
	private int accum_dy;
	private int accum_dz;

	IOSMouse(int width, int height) {
		super(Mouse.EVENT_SIZE);
		this.width = width;
		this.height = height;
		last_x = width / 2;
		last_y = height / 2;
	}

	synchronized void setGrabbed(boolean grabbed) {
		this.grabbed = grabbed;
		accum_dx = accum_dy = 0;
	}

	synchronized void setPosition(int x, int y) {
		last_x = x;
		last_y = y;
	}

	synchronized void poll(IntBuffer coord_buffer, ByteBuffer buttons_buffer) {
		if (grabbed) {
			coord_buffer.put(0, accum_dx);
			coord_buffer.put(1, accum_dy);
		} else {
			coord_buffer.put(0, last_x);
			coord_buffer.put(1, last_y);
		}
		coord_buffer.put(2, accum_dz);
		accum_dx = accum_dy = accum_dz = 0;
		int old_position = buttons_buffer.position();
		buttons_buffer.put(buttons, 0, buttons.length);
		buttons_buffer.position(old_position);
	}

	/** A finger at a position (free mouse) */
	synchronized void moveTo(int x, int y, long nanos) {
		accum_dx += x - last_x;
		accum_dy += y - last_y;
		last_x = x;
		last_y = y;
		if (!grabbed)
			put((byte)-1, (byte)0, x, y, 0, nanos);
	}

	/**
	 * A finger moved by so much: the grabbed mouse moves so much; a free one with its cursor hidden (a game that
	 * re-centers it itself) moves its pointer
	 */
	synchronized void moveBy(int dx, int dy, long nanos) {
		accum_dx += dx;
		accum_dy += dy;
		if (grabbed) {
			put((byte)-1, (byte)0, dx, dy, 0, nanos);
		} else {
			last_x = Math.max(0, Math.min(width - 1, last_x + dx));
			last_y = Math.max(0, Math.min(height - 1, last_y + dy));
			put((byte)-1, (byte)0, last_x, last_y, 0, nanos);
		}
	}

	synchronized void setButton(int button, int state, long nanos) {
		if (button < 0 || button >= NUM_BUTTONS)
			return;
		buttons[button] = (byte)state;
		put((byte)button, (byte)state, grabbed ? 0 : last_x, grabbed ? 0 : last_y, 0, nanos);
	}

	synchronized void scroll(int dz, long nanos) {
		accum_dz += dz;
		put((byte)-1, (byte)0, grabbed ? 0 : last_x, grabbed ? 0 : last_y, dz, nanos);
	}

	private void put(byte button, byte state, int coord1, int coord2, int dz, long nanos) {
		event.clear();
		event.put(button).put(state).putInt(coord1).putInt(coord2).putInt(dz).putLong(nanos);
		event.flip();
		putEvent(event);
	}
}
