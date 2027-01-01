use std::{fs, process::Command};

fn read(path: &str) -> String {
    fs::read_to_string(path).unwrap_or_else(|_| "Unavailable".into()).trim().to_string()
}
fn cmd(program: &str, args: &[&str]) -> String {
    Command::new(program).args(args).output().ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .filter(|s| !s.is_empty()).unwrap_or_else(|| "Unavailable".into())
}
fn main() {
    println!("RustLinux system information\n============================");
    let os = read("/etc/os-release");
    let pretty = os.lines().find(|l| l.starts_with("PRETTY_NAME="))
        .unwrap_or("PRETTY_NAME=Unknown").trim_start_matches("PRETTY_NAME=").trim_matches('"');
    println!("OS: {pretty}");
    println!("Kernel: {}", cmd("uname", &["-r"]));
    println!("Architecture: {}", cmd("uname", &["-m"]));
    println!("CPU: {}", read("/proc/cpuinfo").lines()
        .find(|l| l.starts_with("model name"))
        .and_then(|l| l.split(':').nth(1)).unwrap_or("Unknown").trim());
    println!("Memory: {}", read("/proc/meminfo").lines()
        .find(|l| l.starts_with("MemTotal:" )).unwrap_or("Unknown"));
    println!("Desktop session: {}", std::env::var("XDG_CURRENT_DESKTOP").unwrap_or_else(|_| "Not set".into()));
    println!("\nTip: run `lspci -nnk` (install pciutils) to inspect graphics and Wi-Fi devices.");
}
