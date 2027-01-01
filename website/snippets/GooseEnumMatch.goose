import std;

enum Delivery { Waiting, Delivered { days: i64 } }

fn describe(status: Delivery) -> u8[:] {
    match status {
        Waiting => "in transit",
        Delivered detail => if detail.days > 1 { "delivered" } else { "next-day delivery" }
    }
}

fn main() {
    print(describe(Delivery.Waiting));
    print(describe(Delivery.Delivered { days: 1 }));
}
