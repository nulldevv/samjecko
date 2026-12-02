package org.lwjgl.opengl;

import java.nio.ByteBuffer;

import org.lwjgl.input.Keyboard;

/**
 * Kostka: the keyboard: the on-screen controls and the iPad's keyboard send LWJGL key codes and characters
 * (ios_display.m); this keeps the key states and LWJGL's event queue.
 */
final class IOSKeyboard extends EventQueue {
	private final byte[] key_states = new byte[Keyboard.KEYBOARD_SIZE];
	private final ByteBuffer event = ByteBuffer.allocate(Keyboard.EVENT_SIZE);

	IOSKeyboard() {
		super(Keyboard.EVENT_SIZE);
	}

	synchronized void putKey(int key, int state, int character, long nanos) {
		boolean repeat = false;
		if (key > 0 && key < key_states.length) {
			repeat = state == 1 && key_states[key] == 1;
			key_states[key] = (byte)state;
		}
		event.clear();
		event.putInt(key).put((byte)state).putInt(character & 0xffff).putLong(nanos).put(repeat ? (byte)1 : (byte)0);
		event.flip();
		putEvent(event);
	}

	synchronized void poll(ByteBuffer key_down_buffer) {
		int old_position = key_down_buffer.position();
		key_down_buffer.put(key_states);
		key_down_buffer.position(old_position);
	}

	public synchronized void copyEvents(ByteBuffer dest) {
		super.copyEvents(dest);
	}
}
