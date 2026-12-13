# Swift Collections

**Swift Collections** is an open-source package of data structure implementations for the Swift programming language.

[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fapple%2Fswift-collections%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/apple/swift-collections) [![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fapple%2Fswift-collections%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/apple/swift-collections)

## Table of Contents

  * [Stable Data Structures](#stable-data-structures)
      * [`BasicContainers` module](#basiccontainers-module)
      * [`DequeModule` module](#dequemodule-module)
      * [`OrderedCollections` module](#orderedcollections-module)
      * [`BitCollections` module](#bitcollections-module)
      * [`HeapModule` module](#heapmodule-module)
      * [`HashTreeCollections` module](#hashtreecollections-module)
      * [`TrailingElementsModule` module](#trailingelementsmodule-module)
      * [`ContainersPreview` module](#containerspreview-module)
      * [`Collections` module](#collections-module)
  * [Experimental Features](#experimental-features)
    * [`UnstableContainersPreview` package trait](#unstablecontainerspreview-package-trait)
    * [`UnstableHashedContainers` package trait](#unstablehashedcontainers-package-trait)
    * [`UnstableSortedCollections` package trait](#unstablesortedcollections-package-trait)
  * [Project Status](#project-status)
    * [Definition of Public API](#public-api)
    * [Minimum Required Swift Toolchain Version](#minimum-required-swift-toolchain-version)
  * [Using Swift Collections in your project](#using-swift-collections-in-your-project)
  * [Contributing to Swift Collections](#contributing-to-swift-collections)
    * [Branching Strategy](#branching-strategy)
    * [Working on the package](#working-on-the-package)
      * [Fixing a bug or making a small improvement](#fixing-a-bug-or-making-a-small-improvement)
      * [Proposing a small enhancement](#proposing-a-small-enhancement)
      * [Proposing the addition of a new data structure](#proposing-the-addition-of-a-new-data-structure)
  * [Code of Conduct](#code-of-conduct)
  * [Contact information](#contact-information)


## Stable Data Structures

The package currently provides the following types, organized into thematic modules:

#### [`BasicContainers`][BasicContainers] module

Ownership-aware reimplementations of the standard generic collection types `Array`, `Set`, and `Dictionary`.

- [`struct UniqueArray<Element>`][UniqueArray] is a uniquely held, dynamically resizing array.
- [`struct RigidArray<Element>`][RigidArray] is a fixed-capacity array.

[BasicContainers]: https://swiftpackageindex.com/apple/swift-collections/documentation/basiccontainers
[RigidArray]: https://swiftpackageindex.com/apple/swift-collections/documentation/basiccontainers/rigidarray
[UniqueArray]: https://swiftpackageindex.com/apple/swift-collections/documentation/basiccontainers/uniquearray

#### [`DequeModule`][DequeModule] module

Implementations of double-ended queue types, implemented by a ring buffer.

- [`struct Deque<Element>`][Deque] is a classic collection, implementing value semantics with the copy-on-write optimization.
- [`struct UniqueDeque<Element>`][UniqueDeque] is a uniquely held, dynamically resizing, noncopyable deque.
- [`struct RigidDeque<Element>`][RigidDeque] is a fixed-capacity deque implementation.

[DequeModule]: https://swiftpackageindex.com/apple/swift-collections/documentation/dequemodule
[Deque]: https://swiftpackageindex.com/apple/swift-collections/documentation/dequemodule/deque
[RigidDeque]: https://swiftpackageindex.com/apple/swift-collections/documentation/dequemodule/rigiddeque
[UniqueDeque]: https://swiftpackageindex.com/apple/swift-collections/documentation/dequemodule/uniquedeque

#### [`OrderedCollections`][OrderedCollections] module

Provides variants of the standard `Set` and `Dictionary` types with user-defined ordering.

- [`struct OrderedSet<Element>`][OrderedSet] is a `Set` that preserves insertion order.
- [`struct OrderedDictionary<Key, Value>`][OrderedDictionary] is a `Dictionary` that preserves insertion order.

[OrderedCollections]: https://swiftpackageindex.com/apple/swift-collections/documentation/orderedcollections
[OrderedSet]: https://swiftpackageindex.com/apple/swift-collections/documentation/orderedcollections/orderedset
[OrderedDictionary]: https://swiftpackageindex.com/apple/swift-collections/documentation/orderedcollections/ordereddictionary

#### [`BitCollections`][BitCollections] module

Provides efficient implementations of bit maps.

- [`struct BitSet`][BitSet] is a more efficient implementation of `Set<Int>`.
- [`struct BitArray`][BitArray] is a more efficient implementation of `Array<Bool>`.

[BitCollections]: https://swiftpackageindex.com/apple/swift-collections/documentation/bitcollections
[BitSet]: https://swiftpackageindex.com/apple/swift-collections/documentation/bitcollections/bitset
[BitArray]: https://swiftpackageindex.com/apple/swift-collections/documentation/bitcollections/bitarray

#### [`HeapModule`][HeapModule] module

- [`struct Heap<Element>`][Heap], a min-max heap backed by an array, suitable for use as a priority queue.

[HeapModule]: https://swiftpackageindex.com/apple/swift-collections/documentation/heapmodule
[Heap]: https://swiftpackageindex.com/apple/swift-collections/documentation/heapmodule/heap

#### [`HashTreeCollections`][HashTreeCollections] module

Persistent hashed collections implementing Compressed Hash-Array Mapped Prefix Trees (CHAMP). These are like `Set` and `Dictionary`, but they support efficient mutations of shared copies of values, without duplicating the unchanged parts.

- [`struct TreeSet<Element>`][TreeSet] is a persistent hashed set.
- [`struct TreeDictionary<Key, Value>`][TreeDictionary] is a persistent hashed dictionary.

[HashTreeCollections]: https://swiftpackageindex.com/apple/swift-collections/documentation/hashtreecollections
[TreeSet]: https://swiftpackageindex.com/apple/swift-collections/documentation/hashtreecollections/treeset
[TreeDictionary]: https://swiftpackageindex.com/apple/swift-collections/documentation/hashtreecollections/treedictionary

#### [`TrailingElementsModule`][TrailingElementsModule] module

- [`struct TrailingArray`][TrailingArray], a low-level, ownership-aware variant of `ManagedBuffer`, for interoperability with C constructs that consist of a fixed-size header directly followed by a variable-size storage buffer.
- [`protocol TrailingElements`][TrailingElements]
- [`struct TrailingPadding<Header>`][TrailingPadding]

[TrailingElementsModule]: https://swiftpackageindex.com/apple/swift-collections/documentation/trailingelementsmodule
[TrailingArray]: https://swiftpackageindex.com/apple/swift-collections/documentation/trailingelementsmodule/trailingarray
[TrailingElements]: https://swiftpackageindex.com/apple/swift-collections/documentation/trailingelementsmodule/trailingelements
[TrailingPadding]: https://swiftpackageindex.com/apple/swift-collections/documentation/trailingelementsmodule/trailingpadding

#### [`ContainersPreview`][ContainersPreview] module

An experimental preview of an ownership-aware container model in Swift. Most of this module's contents are gated behind the [`UnstableContainersPreview`](#unstablecontainerspreview-package-trait) package trait and are not considered stable API. The type below is the only stable entry point:

- [`struct UniqueBox<Value>`][UniqueBox] is a heap-allocated noncopyable wrapper for an arbitrary value.

[ContainersPreview]: https://swiftpackageindex.com/apple/swift-collections/documentation/containerspreview
[UniqueBox]: https://swiftpackageindex.com/apple/swift-collections/documentation/containerspreview/uniquebox

#### [`Collections`][CollectionsModule] module

This module makes the contents of the following modules available with a single import statement:

- [`BitCollections`][BitCollections] ([`struct BitArray`][BitArray] and [`struct BitSet`][BitSet])
- [`DequeModule`][DequeModule] ([`struct Deque<Element>`][Deque], [`struct RigidDeque<Element>`][RigidDeque] and [`struct UniqueDeque<Element>`][UniqueDeque])
- [`HeapModule`][HeapModule] ([`struct Heap<Element>`][Heap])
- [`OrderedCollections`][OrderedCollections] ([`struct OrderedSet<Element>`][OrderedSet] and [`struct OrderedDictionary<Key, Value>`][OrderedDictionary])
- [`HashTreeCollections`][HashTreeCollections] ([`struct TreeSet<Element>`][TreeSet], [`struct TreeDictionary<Key, Value>`][TreeDictionary])

[CollectionsModule]: https://swiftpackageindex.com/apple/swift-collections/documentation/collections

## Experimental Features

The package also includes previews of features that aren't ready to be declared source-stable yet. This includes prototypes of basic abstractions that belong in the Swift Standard Library, as well as concrete data structures that aren't ready for production use -- either because they depend on unreleased language/stdlib improvements, or because they still have known API or implementation issues.

These features are disabled by default. The package provides several package traits to allow intrepid early adopters to selectively opt into using them, to validate potential use cases. All APIs and behavior that these traits enable are highly experimental, and completely unstable -- they can (and often will!) change in incompatible ways or they may even get removed with no advance notice, in any new release of the package (including patch releases).

### `UnstableContainersPreview` package trait

This trait enables the following types in the [`ContainersPreview`][ContainersPreview] and [`SpanPreview`][SpanPreview] modules:

- [`struct InputSpan<Element>`][InputSpan] (in `SpanPreview`) is a reference to a contiguous memory region of in-place consumable items.
- [`protocol Container<Element>`][Container] models containers, or constructs that physically store their contents.
- [`protocol BidirectionalContainer<Element>`][BidirectionalContainer] is the container analogue of `BidirectionalCollection`.
- [`protocol RandomAccessContainer<Element>`][RandomAccessContainer] is the container analogue of `RandomAccessCollection`.
- [`protocol PermutableContainer<Element>`][PermutableContainer] models a container that allows items to be arbitrarily reordered (sorted, reversed, etc).
- [`protocol MutableContainer<Element>`][MutableContainer] refines `PermutableContainer` to also support arbitrary element replacements/mutations, like `MutableCollection`.
- [`protocol DrainableContainer<Element>`][DrainableContainer] models a container that allows partial in-place consumption (and removal) of its contents.
- [`protocol RangeReplaceableContainer<Element>`][RangeReplaceableContainer] models a (potentially fixed capacity) container with insert/append/replace operations.
- [`protocol DynamicContainer<Element>`][DynamicContainer] refines `RangeReplaceableContainer` to add operations that require dynamic storage sizing.
- [`protocol Producer<Element, Failure>`][Producer] models a generative iterator -- an abstraction for producing items on demand.
- [`protocol CountedProducer<Element, Failure>`][CountedProducer] refines `Producer` to add a precise count of remaining elements.
- [`protocol Drain<Element>`][Drain] refines `CountedProducer` to model a source of in-place consumable elements -- primarily for use around container types.
- [`protocol ContainerDrain<Element>`][ContainerDrain] refines `Drain` to allow retrieving a valid index after the items have been drained.
- [`protocol RangeExpression2<Bound>`][RangeExpression2] refines the standard `RangeExpression` to support container subranges.

[SpanPreview]: https://github.com/apple/swift-collections/tree/main/Sources/SpanPreview
[InputSpan]: https://github.com/apple/swift-collections/blob/main/Sources/SpanPreview/InputSpan.swift
