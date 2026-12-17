<*
 Is there a keyboard? SDL says yes on almost every computer: power buttons, volume keys and many mice count as keyboards
 for it. This asks the kernel's list of input devices instead for one that can type letters and is not part of a mouse.
*>
module snooker::gfx;
import std::io;

// Q to P on Linux key codes 16 to 25, in the last word of the KEY bitmap.
const ulong LETTERS = 0x03FF0000;
const int MAX_DEVICES = 64;

struct InputDevice @private
{
	String id;     // bus, vendor, product: the same for all the parts of one device
	String name;
	bool letters;
	bool mouse;
}

fn bool keyboard_present() => @pool()
{
	return lists_keyboard(read_to_end("/proc/bus/input/devices") ?? "");
}

<* The contents of a file that does not know its size, as it is in /proc. In temp memory. *>
fn String? read_to_end(String path)
{
	File f = file::open(path, "rb")!;
	defer (void)f.close();
	DString text;
	text.tinit();
	char[4096] part;
	while (true)
	{
		sz got = f.read(&part) ?? 0;
		if (got == 0) return text.str_view();
		text.append((String)part[:got]);
	}
}

<* Looks for a keyboard in the text of /proc/bus/input/devices. *>
fn bool lists_keyboard(String text) => @pool()
{
	InputDevice[MAX_DEVICES] devices;
	int count;
	foreach (block : text.tsplit("\n\n", skip_empty: true))
	{
		if (count == MAX_DEVICES) break;
		InputDevice* d = &devices[count++];
		foreach (line : block.tsplit("\n", skip_empty: true))
		{
			if (line.starts_with("I: ")) d.id = line[3..line.len - 1];
			if (line.starts_with("N: Name=")) d.name = line[8..].trim("\" ");
			if (line.starts_with("H: ")) d.mouse = line.contains("mouse");
			if (line.starts_with("B: KEY="))
			{
				String[] words = line[7..].trim().tsplit(" ", skip_empty: true);
				if (words.len) d.letters = ((words[^1].to_ulong(16) ?? 0) & LETTERS) == LETTERS;
			}
		}
	}
	foreach (d : devices[:count])
	{
		if (!d.letters) continue;
		// Mice with extra buttons pretend to have a keyboard, and some keyboards a mouse. What the device is called
		// decides: the shortest name of its parts is its own, the others have "Mouse" or "Keyboard" added to it.
		bool mouse = false;
		String name = d.name;
		foreach (part : devices[:count])
		{
			if (part.id != d.id) continue;
			mouse |= part.mouse;
			if (part.name.len < name.len) name = part.name;
		}
		if (!mouse || name.to_lower_tcopy().contains("keyboard")) return true;
	}
	return false;
}
