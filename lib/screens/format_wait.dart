String formatEstimatedWait(int seconds) =>
    seconds == 0 ? 'No wait' : '~${(seconds + 59) ~/ 60} min';
