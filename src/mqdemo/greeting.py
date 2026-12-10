import requests


def hello(name):
    return f'Hello, {name}!'


def hello_all(names):
    return [hello(name) for name in names]
