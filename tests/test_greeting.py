from mqdemo.greeting import greet, greet_all


def test_greet():
    assert greet('IGVF') == 'Hello, IGVF!'


def test_greet_all():
    assert greet_all(['a', 'b']) == ['Hello, a!', 'Hello, b!']
