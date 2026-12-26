#![allow(dead_code)]
use std::{collections::HashMap, fmt::{self, Display as D}};

/// An order.
#[derive(Debug, Clone)]
pub struct Order<'a, T: Clone> { pub name: &'a str, items: Vec<T>, pair: (i32, f64) }
enum Kind { Small, Big(u8), Named { size: usize } }
const LIMIT: usize = 0x1F_u8 as usize;
static mut COUNT: [u8; 4] = [0; 4];

impl<'a, T> Display for Order<'a, T> where T: Clone + Send {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result { write!(f, "{} {}", self.name, 1.5e3) }
}

pub async unsafe fn run<F>(mut work: F, count: u32) -> Result<(), Box<dyn Error>>
where F: Fn(i32) -> i32 {
    let total = work(1)?.await + count as i32 * -2;
    let Some(value) = list.iter().map(|x| x + 1).collect::<Vec<_>>() else { return Err(e) };
    if let Kind::Big(n) | Kind::Small = kind && n > 1 { println!("big {n}\n"); }
    'outer: loop { for i in 0..=9 { if i == 3 { break 'outer; } } }
    match value { 0 => {}, 1 | 2 => a.b(), n @ 3..=5 if n > 4 => (), _ => unreachable!() }
    let order = Order { name: "a", ..other };
    let c = 'c'; let b = b'\n'; let r = r#"raw "text""#;
    macro_rules! make { ($x:expr) => { $x + 1 }; }
    std::mem::swap(&mut a, &mut b);
    Ok(())
}
mod tests { use super::*; }
/* a /* nested */ comment */
fn broken( { let x = [1, 2; }
fn never() { let s = "never ends
