<?php

use Illuminate\Support\Facades\Schedule;

Schedule::command('nerofy:prune')->daily();
