from collections import defaultdict


def hello(name):
    return f'Hello, {name}!'


def hello_all(names):
    return [hello(name) for name in names]


def hello_count(names):
    data = defaultdict(int)
    for name in names:
        data[name] += 1
    return data
