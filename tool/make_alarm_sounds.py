"""assets/alram1~4.mp3 (원본) 로 assets/alarms 의 알람음을 만든다.

실행: pip install miniaudio numpy 한 뒤  python tool/make_alarm_sounds.py

- 앱은 이 파일을 끊김 없이 반복해서 튼다. 그래서 소리의 박자에 맞춰 자른다.
  (mp3 는 앞뒤에 짧은 빈 소리가 붙어 반복할 때 끊기므로 wav 로 만든다)
- 원본마다 녹음 크기가 10배까지 달라서 비슷하게 들리도록 맞춘다.
"""
import os
import wave

import miniaudio
import numpy as np

RATE = 32000
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')

# 이름: (원본, 시작 초, 한 박자 어림, 박자 수). 박자가 None 이면 끝 초를 그대로 쓴다.
CUTS = {
    'bell': ('alram1.mp3', 0.10, None, 3.0),
    'digital': ('alram2.mp3', 0.0, 0.945, 4),
    # 4.4초부터는 쉼 없이 이어지다 뚝 끊기므로 앞의 규칙적인 부분만 쓴다.
    'watch': ('alram3.mp3', 0.33, 1.0, 4),
    # 5.5초와 5.7초에 알람을 끄는 딸깍 소리가 있어 그 앞까지만 쓴다.
    'buzzer': ('alram4.mp3', 0.58, 0.5, 8),
}


def read(name):
    d = miniaudio.decode_file(
        os.path.join(ASSETS, name),
        output_format=miniaudio.SampleFormat.FLOAT32, nchannels=1, sample_rate=RATE)
    return np.frombuffer(d.samples, dtype=np.float32).astype(float)


def beat(x, guess):
    """소리 크기의 되풀이를 재서 박자를 정확히 구한다."""
    n = RATE // 1000
    env = np.abs(x[:len(x) // n * n]).reshape(-1, n).mean(axis=1)
    env -= env.mean()
    lags = range(int(guess * 950), int(guess * 1050))
    return max(lags, key=lambda k: np.dot(env[:-k], env[k:]) / (len(env) - k)) / 1000


def clean(x):
    """300Hz 아래 웅웅거리는 잡음을 없앤다 (알람 소리는 모두 그보다 높다)."""
    f = np.fft.rfft(x)
    hz = np.fft.rfftfreq(len(x), 1 / RATE)
    return np.fft.irfft(f * np.clip((hz - 200) / 100, 0, 1), len(x))


def main():
    os.makedirs(os.path.join(ASSETS, 'alarms'), exist_ok=True)
    for name, (source, start, guess, count) in CUTS.items():
        x = clean(read(source))
        a = int(start * RATE)
        step = beat(x[a:a + int((guess or 0) * count * RATE * 1.0)], guess) if guess else None
        length = step * count if step else count - start
        y = x[a:a + int(length * RATE)].copy()
        fade = int(0.008 * RATE)
        y[:fade] *= np.linspace(0, 1, fade)
        y[-fade:] *= np.linspace(1, 0, fade)
        # 소리 나는 부분의 크기를 같게. 튀는 순간은 부드럽게 눌러 찢어지지 않게 한다.
        loud = np.abs(y) > 0.1 * np.abs(y).max()
        y = np.tanh(y * 0.5 / np.sqrt((y[loud] ** 2).mean())) * 0.95
        with wave.open(os.path.join(ASSETS, 'alarms', name + '.wav'), 'wb') as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((y * 32767).astype('<i2').tobytes())
        print(f'{name}: {source} {start:.2f}초부터 {length:.2f}초' + (f' (박자 {step:.3f}초)' if step else ''))


if __name__ == '__main__':
    main()
