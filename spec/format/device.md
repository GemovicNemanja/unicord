# Device files

A device file, `devices/<device>.md` with `type: device`, describes one device that writes into the folder, the one whose slug its logs carry. Each device writes only its own file. The shape is [device.schema.json](device.schema.json); the body is free Markdown and is never parsed.

- **`device`** is the slug the file is named by. A file whose `device` differs is `device_file_mismatch`: it is read as the device its file name names, and never written. A file whose name is not a device slug names no device: it is `device_file_mismatch` all the same, and describes no device.
- **`title`** is the device's name for people, and **`platform`** the system it runs, `macos` on a Mac. **`app_version`** is the version of Unicord that last wrote the file, and **`writes_format`** the format version it writes.
- **`created`** is the instant the device's identity was minted, the same instant its own local record holds, and **`last_seen`** the last instant the device wrote the file. Both are written as machine stamps are ([conventions.md](conventions.md#written-forms)).
- **Reserved** are `hw`, `reads_formats`, `person` and `retired` ([reserved.json](reserved.json)), which the multi-device machinery uses.

How a device mints its slug, when it writes this file and what it does with a file whose `created` is not its own is the store's (`spec/store`, local.md, Device identity).
