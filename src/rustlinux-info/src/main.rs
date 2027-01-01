use std::fs;
use std::process::Command;

fn main() {
    println!("RustLinux system report");
    println!("-----------------------");
    for (label, args) in [("Kernel", vec!["-r"]), ("Architecture", vec!["-m"])] {
        let out = Command::new("uname").args(args).output().ok()
            .filter(|o| o.status.success())
            .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
            .unwrap_or_else(|| "unknown".into());
        println!("{label}: {out}");
    }
    if let Ok(os) = fs::read_to_string("/etc/os-release") {
        if let Some(line) = os.lines().find(|l| l.starts_with("PRETTY_NAME=")) {
            println!("OS: {}", line.trim_start_matches("PRETTY_NAME=").trim_matches('"'));
        }
    }
    if let Ok(mem) = fs::read_to_string("/proc/meminfo") {
        if let Some(line) = mem.lines().find(|l| l.starts_with("MemTotal:")) {
            println!("{line}");
        }
    }
}
