let (price, set_price) = signal(10);
let (quantity, set_quantity) = signal(2);
let total = Memo::new(move |_| price.get() * quantity.get());
Effect::new(move |_| logging::log!("{}", total.get()));
