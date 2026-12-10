from mqdemo.greeting import greet


def test_greet_empty():
    assert greet('') == 'Hello, !'
