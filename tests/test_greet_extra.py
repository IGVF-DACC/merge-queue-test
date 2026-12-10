from mqdemo.greeting import hello


def test_greet_empty():
    assert hello('') == 'Hello, !'
