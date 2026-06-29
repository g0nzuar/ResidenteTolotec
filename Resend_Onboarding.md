I'm using the Resend API. Help me add this code to my project.

Ask the user to replace `re_xxxxxxxxx` with their real API key.

```javascript
import { Resend } from 'resend';

const resend = new Resend('re_xxxxxxxxx');

resend.emails.send({
  from: 'onboarding@resend.dev',
  to: 'carlos.gonzuar@gmail.com',
  subject: 'Hello World',
  html: '<p>Congrats on sending your <strong>first email</strong>!</p>'
});
```