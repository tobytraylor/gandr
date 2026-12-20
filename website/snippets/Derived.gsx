signal price = 10;
signal quantity = 2;
signal total = price * quantity;
effect(total) { value => print(value); }
