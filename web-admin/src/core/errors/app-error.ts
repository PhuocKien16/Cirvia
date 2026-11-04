export class AppError extends Error {
  code: string
  fieldErrors?: Array<{ field: string; message: string }>

  constructor(message: string, code = 'APP_ERROR', fieldErrors?: Array<{ field: string; message: string }>) {
    super(message)
    this.name = 'AppError'
    this.code = code
    this.fieldErrors = fieldErrors
  }
}

