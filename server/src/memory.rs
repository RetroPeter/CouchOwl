//! Arbeitsspeicher ans System zurückgeben.

/// Gibt freien Speicher ans System zurück. Die C-Bibliothek des Images (glibc) behält ihn
/// nach großen Aufgaben sonst: Der Container wirkt dann im Leerlauf so voll wie mittendrin.
/// Auf anderen Systemen (macOS, Windows, musl) tut der Aufruf nichts.
pub fn trim() {
    #[cfg(all(target_os = "linux", target_env = "gnu"))]
    // SAFETY: `malloc_trim` hat keine Vorbedingungen und darf aus jedem Thread laufen; es
    // gibt nur Seiten zurück, die der Allokator selbst als frei führt.
    unsafe {
        libc::malloc_trim(0);
    }
}

#[cfg(all(test, target_os = "linux", target_env = "gnu"))]
mod tests {
    /// Belegter Arbeitsspeicher des Prozesses in MB
    fn resident() -> u64 {
        let statm = std::fs::read_to_string("/proc/self/statm").unwrap();
        let pages: u64 = statm.split(' ').nth(1).unwrap().parse().unwrap();
        pages * 4096 / (1024 * 1024)
    }

    #[test]
    fn freed_memory_in_the_middle_goes_back_to_the_system() {
        // 128 MB in Blöcken zu 64 KB; jeder zweite wird frei. Die freien Blöcke liegen
        // zwischen belegten, deshalb gibt glibc sie von selbst nicht her.
        let mut blocks: Vec<Option<Vec<u8>>> =
            (0..2000).map(|_| Some(vec![1u8; 64 * 1024])).collect();
        for block in blocks.iter_mut().step_by(2) {
            *block = None;
        }
        let before = resident();
        super::trim();
        let after = resident();
        assert!(
            before >= after + 32,
            "vorher {before} MB, nachher {after} MB: nichts zurückgegeben"
        );
        drop(blocks);
    }
}
