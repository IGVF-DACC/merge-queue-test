from mqdemo.greeting import hello, hello_all


def test_greet():
    assert hello('IGVF') == 'Hello, IGVF!'


def test_hello_all():
    assert hello_all(['a', 'b']) == ['Hello, a!', 'Hello, b!']
