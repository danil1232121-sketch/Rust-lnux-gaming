# Установка RustLinux E625 без загрузочной флешки

Этот способ запускает Live ISO с внутреннего диска через уже установленный GRUB2. В ZIP находятся RustLinux-E625-amd64.iso, SHA256SUMS.txt и boot-from-hdd/grub.cfg.

## Условия

Нужен существующий GRUB2 с поддержкой модулей loopback и iso9660. Этот комплект не устанавливает GRUB и не добавляет пункт меню автоматически.

## Подготовка

1. Сделайте резервную копию важных данных.
2. Распакуйте ZIP.
3. Скопируйте RustLinux-E625-amd64.iso в корень раздела внутреннего диска, который останется доступен во время установки.
4. Скопируйте каталог boot-from-hdd рядом с ISO.
5. Добавьте содержимое boot-from-hdd/grub.cfg в конфигурацию существующего GRUB2 (обычно /etc/grub.d/40_custom или /boot/grub/grub.cfg).

menuentry 'Start RustLinux E625 Live from internal disk (no USB)' {
    insmod part_msdos
    insmod part_gpt
    insmod ntfs
    insmod fat
    insmod ext2
    insmod loopback
    insmod iso9660
    search --no-floppy --file --set=root /RustLinux-E625-amd64.iso
    loopback loop /RustLinux-E625-amd64.iso
    linux (loop)/live/vmlinuz boot=live components findiso=/RustLinux-E625-amd64.iso username=user hostname=rustlinux quiet
    initrd (loop)/live/initrd.img
}

6. Обновите меню GRUB2 способом, предусмотренным вашей системой, и перезагрузитесь.
7. Выберите Start RustLinux E625 Live. После загрузки рабочего стола откройте Debian Installer в меню приложений (пакет debian-installer-launcher включён в образ) и установите систему на выбранный диск.

## Очень важно

- Не форматируйте раздел, на котором находится ISO, пока Live-система или установщик его использует.
- Для полной очистки единственного внутреннего диска этот метод не годится, если ISO лежит на том же диске и нет другого сохраняемого раздела/носителя.
- Убедитесь, что есть резервная копия, достаточно свободного места и выбран правильный целевой диск.
- Этот способ требует GRUB2. Он не подтверждает совместимость со штатным загрузчиком LiberNT.

## LiberNT

Официальная документация LiberNT описывает его собственную установку через libernt.exe; запуск сторонних Linux-ядер через FreeLoader не документирован. Поэтому прямой запуск RustLinux из стандартного меню LiberNT пока не гарантируется. Если у тебя только штатный LiberNT без GRUB2 или другого совместимого загрузчика, эта инструкция не позволит начать установку без дополнительного загрузочного способа.

Debian описывает GRUB loopback и findiso для запуска Live ISO с диска: https://wiki.debian.org/BootUsbWithGrubRescue
Пакет Debian Installer Launcher предназначен для Debian Live: https://packages.debian.org/trixie/debian-installer-launcher
