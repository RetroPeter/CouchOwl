//! Die kräftigste Farbe eines Bilds. Danach färbt die App die Seite eines Titels.

use std::path::Path;

/// Farbkreis in so viele Abschnitte geteilt; die Farbe kommt aus dem gewichtigsten
const HUES: usize = 12;
/// Blasse und sehr dunkle Bildpunkte sagen nichts über die Farbe des Bilds
const MIN_SATURATION: f32 = 0.2;
const MIN_VALUE: f32 = 0.2;
/// Unter diesem Anteil farbiger Bildpunkte gilt das Bild als grau: keine Farbe
const MIN_COLORFUL_SHARE: f32 = 0.03;

/// Liest das Bild und liefert seine Farbe als „#RRGGBB“. `None`: nicht lesbar oder grau.
pub fn of_image(path: &Path) -> Option<String> {
    let mut reader = image::ImageReader::open(path)
        .ok()?
        .with_guessed_format()
        .ok()?;
    // Ein präpariertes Bild darf den Server nicht um Arbeitsspeicher bringen
    let mut limits = image::Limits::default();
    limits.max_alloc = Some(256 * 1024 * 1024);
    reader.limits(limits);
    let small = reader.decode().ok()?.thumbnail(64, 64).to_rgb8();
    let [r, g, b] = dominant(small.pixels().map(|p| p.0))?;
    Some(format!("#{r:02X}{g:02X}{b:02X}"))
}

/// Mittlere Farbe des Farbtons, der im Bild am stärksten vertreten ist. Kräftige und helle
/// Bildpunkte zählen mehr als blasse.
pub fn dominant(pixels: impl Iterator<Item = [u8; 3]>) -> Option<[u8; 3]> {
    let mut weight = [0f32; HUES];
    let mut sum = [[0f32; 3]; HUES];
    let (mut total, mut colorful) = (0u32, 0u32);
    for [r, g, b] in pixels {
        total += 1;
        let (rf, gf, bf) = (f32::from(r), f32::from(g), f32::from(b));
        let (max, min) = (rf.max(gf).max(bf), rf.min(gf).min(bf));
        let value = max / 255.0;
        let saturation = if max > 0.0 { (max - min) / max } else { 0.0 };
        if saturation < MIN_SATURATION || value < MIN_VALUE {
            continue;
        }
        colorful += 1;
        // Farbton in Grad
        let delta = max - min;
        let hue = 60.0
            * if max == rf {
                ((gf - bf) / delta).rem_euclid(6.0)
            } else if max == gf {
                (bf - rf) / delta + 2.0
            } else {
                (rf - gf) / delta + 4.0
            };
        let slot = ((hue / 360.0 * HUES as f32) as usize).min(HUES - 1);
        let w = saturation * value;
        weight[slot] += w;
        for (acc, channel) in sum[slot].iter_mut().zip([rf, gf, bf]) {
            *acc += channel * w;
        }
    }
    if total == 0 || (colorful as f32) < total as f32 * MIN_COLORFUL_SHARE {
        return None;
    }
    let best = (0..HUES).max_by(|a, b| weight[*a].total_cmp(&weight[*b]))?;
    Some(sum[best].map(|channel| (channel / weight[best]).round() as u8))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn many(color: [u8; 3], count: usize) -> impl Iterator<Item = [u8; 3]> {
        std::iter::repeat_n(color, count)
    }

    #[test]
    fn strongest_hue_wins_over_larger_dull_areas() {
        // Viel dunkler Himmel, etwas blasses Grau, ein kräftiger roter Mond
        let poster = many([10, 12, 20], 600)
            .chain(many([120, 118, 115], 200))
            .chain(many([214, 92, 52], 150))
            .chain(many([40, 60, 200], 50));
        assert_eq!(dominant(poster), Some([214, 92, 52]));
        // Zwei Töne desselben Abschnitts ergeben ihre Mitte, nach Kraft gewichtet
        let [r, g, b] = dominant(many([0, 200, 100], 10).chain(many([0, 100, 50], 10))).unwrap();
        assert!(
            r == 0 && (150..200).contains(&g) && (75..100).contains(&b),
            "{r} {g} {b}"
        );
    }

    #[test]
    fn grey_black_and_empty_have_no_color() {
        assert_eq!(dominant(many([128, 128, 128], 100)), None);
        assert_eq!(dominant(many([0, 0, 0], 100)), None);
        assert_eq!(dominant(std::iter::empty()), None);
        // Ein paar bunte Bildpunkte in einem grauen Bild sind Zufall
        assert_eq!(
            dominant(many([90, 90, 90], 990).chain(many([255, 0, 0], 10))),
            None
        );
    }

    #[test]
    fn reads_image_files() {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("plakat.png");
        image::RgbImage::from_pixel(40, 60, image::Rgb([30, 160, 110]))
            .save(&file)
            .unwrap();
        assert_eq!(of_image(&file).as_deref(), Some("#1EA06E"));
        std::fs::write(dir.path().join("kaputt.jpg"), b"kein bild").unwrap();
        assert_eq!(of_image(&dir.path().join("kaputt.jpg")), None);
        assert_eq!(of_image(&dir.path().join("fehlt.jpg")), None);
    }
}
