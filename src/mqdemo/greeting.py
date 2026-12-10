import requests


def hello(name):
    return f'Hello, {name}!'


def hello_all(names):
    return [hello(name) for name in names]


def remote_hello(names):
    for name in names:
        requests.get(f'https://hello.com/{name}')
