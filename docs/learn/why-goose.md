---
title: "Why Goose / Gandr"
description: "The Goose language choices that make it the foundation for Gandr."
eyebrow: "GETTING STARTED"
---

# Why Goose

Gandr is built on Goose. This article explains that language foundation; read
[Why Gandr](why-gandr.md) for the framework’s motivation and goals.


Goose compiles to native code and checks memory safety without Rust-style lifetime annotations or C/C++ allocation and freeing. The compiler infers reference lifetimes; ownership constraints still apply.

**Source and attribution:** We took the following ideas from the Goose authors’ [Why Goose](https://aardappel.github.io/goose/index.html#why-goose) and [Features](https://aardappel.github.io/goose/index.html#features) sections and adapted their explanations for Gandr. Read [the original page](https://aardappel.github.io/goose/index.html) for the authoritative rules, limitations and benchmark evidence.

## What Goose brings

### **Memory-safe systems programming without lifetime annotations**

Goose checks reference roots and ownership at compile time, while avoiding a separate lifetime language and an unsafe escape hatch. Gandr inherits this as a design foundation; Gandr’s own compiler profiles remain narrower than the full Goose language.

### **Data stacks instead of a general-purpose heap**

Goose organizes dynamic storage into compiler-managed data stacks and releases a scope’s storage together. The model avoids a garbage collector, reference counting and per-object destructors.

### **Stable references while growable data expands**

Goose’s growable containers are designed so a reference to an element remains valid as the container grows. This removes a class of reserve-and-rebind bookkeeping that other systems languages require.

### **Nested values stored inline**

Strings, records and nested arrays can be represented as one contiguous value rather than a graph of separately allocated objects. The tradeoff is that some variable-sized collections are sequential and need an explicit index when random access is required.

### **Enums sized for their variants**

Goose supports fixed and variable representations for algebraic data types. A program can choose indexable fixed storage or compact variant-sized storage according to the container’s needs.

### **Relative links narrower than machine pointers**

Typed relative references can be stored as small offsets, making linked structures compact and position-independent. Goose validates links when data is loaded rather than relying on pointer fixups.

### **Verified data can be saved and loaded as bytes**

Self-relative layouts can be serialized directly, then checked for valid lengths, tags and links when read. This is a Goose capability; Gandr does not yet expose it as a web framework API.

### **In-place construction**

Values are constructed at their final destination through nested calls. Goose can therefore build a record or collection without a temporary result and an extra copy.

### **Errors can return across call frames**

Goose’s checked `return ... from ...` mechanism lets a deeply nested parser return an error to its designated caller while intermediate functions keep ordinary signatures. Gandr documentation references this foundation but does not redefine the Goose construct.

### **Generics and function blocks without closure objects**

Goose treats generic function values as compile-time entities that can be specialized and inlined. This supports concise higher-order code without requiring escaping closures or a runtime function-object representation.

### **Threads communicate through typed queues**

Goose workers have separate memory and exchange flat typed values through queues. The model avoids shared mutable memory, locks and data races in the language’s thread model.

### **Direct C interop and a C compilation path**

Goose emits C and can bind supported signatures to C functions. The upstream compiler can also use its in-process TinyCC path; Gandr uses the same native foundation while adding its own browser/Wasm tooling.

### **Goose benchmarks versus C++ and safe Rust**

Goose reports faster execution and lower memory use than C++ and safe Rust in its own benchmark suite, attributing the results to its layouts and memory model. Gandr treats those as goals and influences, not as measured Gandr performance claims; current measurements live on the [Benchmarks](../../website/benchmarks/README.md) page.

### **Limitations and tradeoffs**

Data placement matters. Recursive work and variable-size collections have restrictions; function values cannot escape and compilation covers the whole program. A stale pool reference can still be a logic error. The upstream limitations section explains these tradeoffs.
