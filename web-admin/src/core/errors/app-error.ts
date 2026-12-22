export class AppError extends Error {
  code: string
  status?: number
  fieldErrors?: Array<{ field: string; message: string }>

  constructor(
    message: string,
    code = 'APP_ERROR',
    fieldErrors?: Array<{ field: string; message: string }>,
    status?: number
  ) {
    super(message)
    this.name = 'AppError'
    this.code = code
    this.fieldErrors = fieldErrors
    this.status = status
  }
}
