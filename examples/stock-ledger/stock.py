"""Summarize a synthetic stock movement journal."""

import json
from pathlib import Path
import re
import sys


def balances(lines):
    stock = {}
    for row in lines:
        sku, change = row.rstrip("\r\n").split(",")
        if not re.fullmatch("[A-Z][A-Z0-9-]{0,31}", sku) or not re.fullmatch(
            "-?[1-9][0-9]{0,8}", change
        ):
            raise ValueError
        stock[sku] = stock.get(sku, 0) + int(change)
        if stock[sku] < 0:
            raise ValueError
    if not stock:
        raise ValueError
    return stock


def main(args):
    mode, source, *options = args
    with Path(source).open(encoding="utf-8") as stream:
        stock = balances(stream)
    if mode == "balance" and not options:
        return stock
    if mode == "reorder" and len(options) == 1 and options[0].isdecimal():
        threshold = int(options[0])
        return sorted(sku for sku, count in stock.items() if count <= threshold)
    raise ValueError


if __name__ == "__main__":
    try:
        print(json.dumps(main(sys.argv[1:]), sort_keys=True))
    except (OSError, ValueError):
        sys.exit(2)
