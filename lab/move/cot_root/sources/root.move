// Copyright (c) 2026
// SPDX-License-Identifier: Apache-2.0

module cot_root::root {
    use iota::object::{Self, ID, UID};
    use iota::transfer;
    use iota::tx_context::TxContext;
    use std::option::{Self, Option};

    const ERootFilled: u64 = 0;

    public struct Root has key {
        id: UID,
        g: Option<ID>,
    }

    fun init(ctx: &mut TxContext) {
        transfer::share_object(Root {
            id: object::new(ctx),
            g: option::none(),
        });
    }

    public fun set_g(root: &mut Root, g: ID) {
        assert!(option::is_none(&root.g), ERootFilled);
        option::fill(&mut root.g, g);
    }
}
