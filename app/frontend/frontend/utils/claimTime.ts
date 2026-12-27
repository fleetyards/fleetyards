// The game files give claim times as decimal minutes, 5.83 for 5:50. From an
// hour on the seconds are dropped.
export function claimTimeKey(minutes: number) {
  const seconds = Math.round(minutes * 60);

  if (seconds >= 3600) {
    const rounded = Math.round(seconds / 60);

    return {
      key: "labels.insurance.timeWithHours",
      parts: {
        hours: String(Math.floor(rounded / 60)),
        minutes: String(rounded % 60),
      },
    };
  }

  return {
    key: "labels.insurance.time",
    parts: {
      minutes: String(Math.floor(seconds / 60)),
      seconds: String(seconds % 60).padStart(2, "0"),
    },
  };
}
