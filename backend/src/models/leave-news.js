const { notify, findStaffIds } = require('./notification');

const countText = (days) => `${days} day${days === 1 ? '' : 's'}`;

// Who hears about each step of a leave, and what they read
async function tellAboutLeave(event, leave) {
  const applicant = [leave.userId];
  const heads = await findStaffIds('department_head', leave.departmentId);
  const registrars = await findStaffIds('registrar');

  const { applicantName: name, leaveTypeName: leaveType } = leave;
  const days = (leave.expectedReturnDate ? 'about ' : '') + countText(leave.requestedDays);
  const byRegistrar = Boolean(leave.registrarActionAt);
  const comment = byRegistrar ? leave.registrarComment : leave.headComment;

  const send = (userIds, title, body) =>
    notify(userIds, {
      // A joining date can be corrected, so it may be sent again
      key: `${event}-${leave.id}${event.startsWith('joining') ? `-${Date.now()}` : ''}`,
      type: event,
      title,
      body,
      leaveId: leave.id,
    });

  switch (event) {
    case 'leave_submitted':
      await send(heads, 'New Leave Request Submitted', `${name} submitted an application for ${leaveType}, ${days}.`);
      await send(
        applicant,
        'Leave Application Submitted',
        `Your ${leaveType} application for ${days} was submitted for approval.`
      );
      break;
    case 'leave_forwarded':
      await send(
        registrars,
        'Leave Application Forwarded',
        `Leave request for ${name} has been recommended and forwarded by Department Head.`
      );
      await send(applicant, 'Application Forwarded', `Your ${leaveType} application was endorsed by Department Head.`);
      break;
    case 'leave_approved':
      await send(
        applicant,
        'Leave Application Approved!',
        `Your ${leaveType} request has received final approval from the Registrar.`
      );
      break;
    case 'leave_rejected':
      await send(
        applicant,
        'Leave Application Rejected',
        `Your ${leaveType} request was rejected by ${byRegistrar ? 'the Registrar' : 'Department Head'}.` +
          (comment ? ` Comment: ${comment}` : '')
      );
      break;
    case 'leave_cancelled':
      // The Registrar knows about the request only after the Head forwarded it
      await send(
        leave.headActionAt ? [...heads, ...registrars] : heads,
        'Leave Application Cancelled',
        `${name} has cancelled their ${leaveType} application.`
      );
      break;
    case 'joining_submitted':
      await send(heads, 'Joining Date Submitted', `${name} is back from sick leave. Please confirm the joining date.`);
      break;
    case 'joining_confirmed':
      await send(
        applicant,
        'Joining Date Confirmed',
        `Your joining date was confirmed. Your ${leaveType} is ${countText(leave.finalDays)}.`
      );
      break;
  }
}

module.exports = { tellAboutLeave };
