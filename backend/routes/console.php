<?php

use Illuminate\Support\Facades\Schedule;

Schedule::command('nerofy:prune')->daily();
Schedule::command('orders:expire')->everyMinute()->withoutOverlapping();
Schedule::command('payments:reconcile')->everyFiveMinutes()->withoutOverlapping();
