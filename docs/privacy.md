# Privacy

Plain Brush collects no data. The developer gets nothing from the app: no account, no analytics, no ads, no tracking.

## What the app stores

The app stores these data on your device only:

- The model, the firmware version, the serial number and the Bluetooth identifier of your toothbrush, and the name and
  the color that you choose for it. An Oral-B gives its Bluetooth address in place of a serial number
- The last battery level, mode and intensity, and the time of the last connection
- The brush heads: the number of the chip, the kind and the wear
- Your brushing sessions: number, date, the difference to UTC, length, target time, mode, intensity and pressure, and how
  many of them the app wrote to Apple Health
- The Bluetooth identifier of a toothbrush that you picked only for a report, until you remove this toothbrush
- How many brushings are left until the app asks for a review, and if it has asked before

The app needs the serial number to know your toothbrush again when your device gives it another identifier. If your
device makes backups, these data are a part of them. "Remove Brush" in the settings deletes the data of one toothbrush.
Delete the app to delete all its data from the device.

The app for Apple Watch connects to the toothbrush that is switched on near it and shows live values only. It stores
nothing.

## Apple Health

This is off until you turn it on in the settings. The app then writes the start and the end of each brushing to Apple
Health, with a code that prevents double entries. It reads nothing from Apple Health. What the app wrote stays there when
you delete the app. You can delete it in the Health app.

## Export

"Export Sessions" makes a file with your sessions. It goes only where you send it.

## Bluetooth

The app uses Bluetooth only to connect to your toothbrush: on the iPhone to the one that you choose, on the Apple Watch
to the one that is switched on near it. It reads the values above, and more values only for a report. The iPhone app also
sets the clock of a Sonicare, so that your sessions get the correct date. It changes nothing on an Oral-B. The app does
not ask for your location.

## Internet

The app has no server and sends nothing over the internet. The links in the app open in your browser.

## Reviews

After some brushings, the app asks your device to show the request of Apple for a rating or a review in the App Store.
Your device decides if it shows the request, and you can turn off these requests for all apps in its settings. What you
enter goes to Apple. The app does not learn if you answered.

## Reports

You can send a report about a toothbrush or a brush head that the app does not know. The app makes a report only when you
ask for it.

- **Toothbrush:** the app connects to the toothbrush that you choose, reads what it sends over Bluetooth, and changes
  nothing on it. The report has these values, how many seconds after the start they came, the Bluetooth name, and the
  versions of the app and the system. The app leaves out the serial number, the Bluetooth address, the number of the chip
  in the brush head, the clock and your brushing sessions. It can miss one of them on a toothbrush of a new kind, so read
  the report before you send it.
- **Last brushing:** an Oral-B can also give the record of its last brushing: the number, the start, the length, the
  target time, the mode, the pressure, the battery level, the number of the user in the app of its brand, and values
  without a known meaning. This helps to find errors, so the email has the record, together with the clock and the time
  zone of the toothbrush. Turn "Include Last Brushing" off to leave them out.
- **Copy for GitHub:** it never has this record, a date or a time of day. As each report, it can show the live values of
  the toothbrush, such as the timer, the mode and the battery level.
- **Brush head:** the report has the data of the head, the model and firmware of your toothbrush, and the versions of the
  app and the system. It leaves out the serial number and the number of the chip.

You can read each report before you send it, and only you can send it:

- **Email:** the app opens a draft in your mail app. The developer gets the email and your address, and uses them only to
  answer you and to support your toothbrush or brush head.
- **GitHub:** the app copies the report and opens a form on GitHub in your browser. The link to the form has only a title:
  the brand and the model number of the toothbrush, or the number of the kind of brush head. GitHub gets the report only
  when you paste it there. An issue on GitHub is public and shows the name of your GitHub account.

## Contact

Questions: <alex@otherguy.dev>
