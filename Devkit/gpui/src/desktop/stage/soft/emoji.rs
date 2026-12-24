use super::emoji;
use gpui::{Bounds, DevicePixels, FontId, GlyphId, RenderGlyphParams};
use std::rc::Rc;

const MAX_BYTES: usize = 4 << 20;
const MAX_PICTURES: usize = 1024;
const MAX_IDLE_FRAMES: u32 = 240;
const OUTLINE_STEP: f32 = 1. / 16.;

type Id = (FontId, GlyphId);

struct Picture {
    id: Id,
    smallest: f32,
    largest: f32,
    place: Bounds<DevicePixels>,
    pixels: Rc<[u8]>,
    used: u32,
}

impl Picture {
    fn shows(&self, id: Id, size: f32) -> bool {
        let is_bitmap = self.largest - self.smallest >= OUTLINE_STEP;
        self.id == id && (size == self.smallest || size == self.largest || is_bitmap && self.smallest < size && size < self.largest)
    }
}

#[derive(Default)]
pub(super) struct Kept {
    pictures: Vec<Picture>,
    frame: u32,
}

impl Kept {
    pub(super) fn get(&mut self, params: &RenderGlyphParams) -> Option<(Bounds<DevicePixels>, Rc<[u8]>)> {
        if cfg!(any(target_os = "macos", target_os = "windows")) {
            return emoji(params).map(|(place, pixels)| (place, pixels.into()));
        }
        let (id, size) = ((params.font_id, params.glyph_id), f32::from(params.font_size) * params.scale_factor);
        if let Some(known) = self.find(id, size) {
            return Some(known);
        }
        let (place, pixels) = emoji(params)?;
        Some(self.keep(id, size, place, pixels))
    }

    pub(super) fn sweep(&mut self) {
        self.frame = self.frame.wrapping_add(1);
        self.pictures.retain(|known| self.frame.wrapping_sub(known.used) <= MAX_IDLE_FRAMES);
    }

    fn find(&mut self, id: Id, size: f32) -> Option<(Bounds<DevicePixels>, Rc<[u8]>)> {
        let known = self.pictures.iter_mut().find(|known| known.shows(id, size))?;
        known.used = self.frame;
        Some((known.place, Rc::clone(&known.pixels)))
    }

    fn keep(&mut self, id: Id, size: f32, place: Bounds<DevicePixels>, pixels: Vec<u8>) -> (Bounds<DevicePixels>, Rc<[u8]>) {
        if let Some(known) = self.pictures.iter_mut().find(|known| known.id == id && known.place == place && *known.pixels == *pixels) {
            (known.smallest, known.largest, known.used) = (known.smallest.min(size), known.largest.max(size), self.frame);
            return (place, Rc::clone(&known.pixels));
        }
        let pixels: Rc<[u8]> = pixels.into();
        if pixels.len() <= MAX_BYTES {
            while self.pictures.len() >= MAX_PICTURES || self.bytes() + pixels.len() > MAX_BYTES {
                let Some(oldest) = (0..self.pictures.len()).max_by_key(|index| self.frame.wrapping_sub(self.pictures[*index].used)) else { break };
                self.pictures.swap_remove(oldest);
            }
            self.pictures.push(Picture { id, smallest: size, largest: size, place, pixels: Rc::clone(&pixels), used: self.frame });
        }
        (place, pixels)
    }

    fn bytes(&self) -> usize {
        self.pictures.iter().map(|known| known.pixels.len()).sum()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use gpui::{point, size as area};

    const WAVE: Id = (FontId(0), GlyphId(1));

    fn strike(size: f32) -> (Bounds<DevicePixels>, Vec<u8>) {
        let [left, top, width, height] = [9., -101., 136., 128.].map(|side: f32| DevicePixels((side * (size / 109.)) as i32));
        (Bounds::new(point(left, top), area(width, height)), vec![u8::from(size == 109.); 4])
    }

    fn outline(size: f32) -> (Bounds<DevicePixels>, Vec<u8>) {
        let [edge, hair] = [size * 0.8, size * 0.3].map(f32::fract);
        let covered = [edge, 1. - (hair * 2. - 1.).abs()].map(|part| (part * 255.) as u8).to_vec();
        (Bounds::new(point(DevicePixels(0), DevicePixels(0)), area(DevicePixels((size * 0.8) as i32), DevicePixels(1))), covered)
    }

    fn sizes(count: usize, from: f32, to: f32) -> impl Iterator<Item = f32> {
        let mut state = 7_u32;
        (0..count).map(move |_| {
            state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            from + (state >> 8) as f32 / 16_777_216. * (to - from)
        })
    }

    fn drawn(font: fn(f32) -> (Bounds<DevicePixels>, Vec<u8>), sizes: impl Iterator<Item = f32>) -> usize {
        let (mut kept, mut count) = (Kept::default(), 0);
        for size in sizes {
            let (place, pixels) = font(size);
            let (shown, known) = kept.find(WAVE, size).unwrap_or_else(|| {
                count += 1;
                kept.keep(WAVE, size, place, pixels.clone())
            });
            assert!((shown, &*known) == (place, &*pixels), "{size}");
        }
        count
    }

    #[test]
    fn a_size_between_two_with_the_same_picture_shows_that_picture() {
        assert!(drawn(strike, sizes(4_000, 8., 40.)) < 1_000);
        assert_eq!(drawn(strike, [109.4, 109., 109.1, 109.2, 109.3].into_iter()), 3);
    }

    #[test]
    fn an_outline_is_drawn_again_for_every_new_size() {
        drawn(outline, sizes(4_000, 8., 40.));
        drawn(outline, (0..4_000).map(|step| 20. + (step * 1_237 % 4_000) as f32 / 40_000.));
        assert_eq!(drawn(outline, [20., 20.3, 20.1, 20., 20.3].into_iter()), 3);
    }

    #[test]
    fn a_glyph_of_another_font_has_its_own_picture() {
        let mut kept = Kept::default();
        kept.keep(WAVE, 20., strike(20.).0, vec![1; 4]);
        assert!(kept.find((FontId(1), GlyphId(1)), 20.).is_none() && kept.find((FontId(0), GlyphId(2)), 20.).is_none());
        kept.keep((FontId(1), GlyphId(1)), 20., strike(20.).0, vec![2; 4]);
        assert_eq!([*kept.find(WAVE, 20.).unwrap().1, *kept.find((FontId(1), GlyphId(1)), 20.).unwrap().1].map(|pixels| pixels[0]), [1, 2]);
    }

    #[test]
    fn the_picture_that_was_drawn_longest_ago_makes_room() {
        let mut kept = Kept::default();
        for glyph in 0..4 {
            kept.keep((FontId(0), GlyphId(glyph)), 20., strike(20.).0, vec![glyph as u8; MAX_BYTES / 4]);
            kept.sweep();
        }
        assert_eq!(kept.bytes(), MAX_BYTES);
        assert!(kept.find((FontId(0), GlyphId(0)), 20.).is_some());
        kept.keep((FontId(0), GlyphId(4)), 20., strike(20.).0, vec![4; 4]);
        assert!(kept.bytes() <= MAX_BYTES);
        assert_eq!([0, 1, 2, 3, 4].map(|glyph| kept.find((FontId(0), GlyphId(glyph)), 20.).is_some()), [true, false, true, true, true]);
        let (_, pixels) = kept.keep(WAVE, 20., strike(20.).0, vec![5; MAX_BYTES + 1]);
        assert_eq!((pixels.len(), kept.pictures.len(), kept.find(WAVE, 20.).is_some()), (MAX_BYTES + 1, 4, false));
    }

    #[test]
    fn many_different_emoji_stay_within_the_limit() {
        let mut kept = Kept::default();
        for glyph in 0..3 * MAX_PICTURES as u32 {
            kept.keep((FontId(0), GlyphId(glyph)), 20., strike(20.).0, vec![0; 4]);
            assert!(kept.pictures.len() <= MAX_PICTURES);
        }
        assert_eq!(kept.pictures.len(), MAX_PICTURES);
    }

    #[test]
    fn a_picture_goes_when_no_frame_draws_it_any_more() {
        let mut kept = Kept::default();
        for glyph in [1, 2] {
            kept.keep((FontId(0), GlyphId(glyph)), 20., strike(20.).0, vec![0; 4]);
        }
        for _ in 0..MAX_IDLE_FRAMES {
            kept.sweep();
        }
        assert!(kept.find(WAVE, 20.).is_some());
        kept.sweep();
        assert_eq!([1, 2].map(|glyph| kept.find((FontId(0), GlyphId(glyph)), 20.).is_some()), [true, false]);
    }
}

#[cfg(all(test, feature = "capture"))]
mod shots {
    use super::{super::{Group, Part, shots::written}, *};
    use crate::desktop::{blend::capture::shot, stage::STAGE};
    use gpui::px;
    use std::cell::Cell;

    #[test]
    fn a_kept_emoji_has_the_pixels_of_a_new_one_in_every_size_and_scale() {
        thread_local! {
            static SEEN: Cell<[usize; 3]> = const { Cell::new([0; 3]) };
        }
        fn scene() {
            written(c"👋", 1.);
            let params = STAGE.with_borrow(|s| {
                let group = Group::gather(&s.frame.items, 0, &s.frame.stops, &[]).unwrap();
                group.parts.iter().find_map(|(_, part)| if let Part::Glyph { params, .. } = part { Some(params.clone()) } else { None }).unwrap()
            });
            let (mut kept, mut count, mut colored) = (Kept::default(), 0, 0);
            for scale_factor in [1., 1.25, 2., 0.8] {
                for step in 0..500 {
                    let font_size = px(12. + (step * 379 % 500) as f32 / 40.);
                    let params = RenderGlyphParams { font_size, scale_factor, ..params.clone() };
                    let ((place, pixels), (shown, known)) = (emoji(&params).unwrap(), kept.get(&params).unwrap());
                    assert!((shown, &*known) == (place, &*pixels), "{font_size:?} {scale_factor}");
                    count += 1;
                    colored += usize::from(known.as_chunks::<4>().0.iter().any(|[r, _, b, _]| r.abs_diff(*b) > 60));
                }
            }
            SEEN.set([count, colored, kept.pictures.len()]);
        }
        shot("emoji-sizes", 60., scene);
        let [count, colored, pictures] = SEEN.get();
        assert_eq!(count, 2_000);
        assert!(!cfg!(target_os = "linux") || colored < count || (1..500).contains(&pictures), "{pictures}");
    }
}
